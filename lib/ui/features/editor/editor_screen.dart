import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart' hide Caption;

import '../../../data/services/background_remover.dart';
import '../../../data/services/sticker_encoder.dart';
import '../../../domain/models/sticker_edit.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/emoji_picker.dart';
import '../../core/theme.dart';
import 'cutout.dart';
import 'editor_widgets.dart';
import 'sticker_painting.dart';

/// The editor's tools, one open at a time. Gestures on the picture only ever
/// change what the open tool is about, so the photo and the text never get
/// moved by mistake.
enum EditorTool { trim, crop, text, background, emoji }

/// Frames, captions and (for videos) trims one sticker before it is made.
/// Everything is previewed live in a square exactly as it will come out.
class StickerEditorScreen extends StatefulWidget {
  const StickerEditorScreen({
    super.key,
    required this.path,
    required this.isVideo,
    required this.encoder,
    required this.remover,
    required this.sheet,
    this.initialEmojis = const ['😀'],
    this.initialBorder = true,
    this.recipe,
  });

  /// The photo or video. With a [recipe], its source.
  final String path;
  final bool isVideo;
  final StickerEncoder encoder;
  final BackgroundRemover remover;
  final SheetColor sheet;

  /// Emoji the sticker starts with, when editing one that exists.
  final List<String> initialEmojis;

  /// Off when editing an old sticker that already has its border.
  final bool initialBorder;

  /// Settings to start from, when reopening a sticker made in this editor.
  final StickerRecipe? recipe;

  @override
  State<StickerEditorScreen> createState() => _StickerEditorScreenState();
}

class _StickerEditorScreenState extends State<StickerEditorScreen> {
  final _captionText = TextEditingController();
  late Framing _framing = widget.recipe?.framing ?? const Framing();
  late Caption _caption = widget.recipe?.caption ?? const Caption();
  late var _emojis = widget.initialEmojis;
  late bool _border = widget.recipe?.border ?? widget.initialBorder;
  late EditorTool _tool = widget.isVideo ? EditorTool.trim : EditorTool.crop;
  bool _making = false;
  bool _failed = false;

  // Photo
  Uint8List? _photoPng;
  ui.Image? _original;
  Cutout? _cutout;
  bool _removeBackground = false;
  bool _removing = false;
  bool _brushing = false;
  bool _erasing = true;

  /// Brush radius, in fractions of the preview's side.
  double _brush = 0.05;

  // Video
  VideoPlayerController? _video;
  File? _strip;
  Duration _length = Duration.zero;
  Duration _start = Duration.zero;
  Duration _end = Duration.zero;

  /// Whether the sticker keeps the clip's sound; the preview plays it too.
  late bool _sound = widget.recipe?.sound ?? true;
  bool _scrubbing = false;
  Duration? _pendingSeek;
  bool _seeking = false;

  /// The settings when the editor opened, to tell if anything changed.
  Object? _opened;

  Object _settings() => (
    _framing,
    _caption,
    _border,
    _emojis.join(),
    _removeBackground,
    _start,
    _end,
    _cutout?.canUndo ?? false,
    _sound,
  );

  bool get _changed => _opened != null && _opened != _settings();

  // Gesture start values.
  Framing _baseFraming = const Framing();
  Caption _baseCaption = const Caption();
  Offset _focal = Offset.zero;
  bool _dragging = false;

  ui.Image? get _picture =>
      _removeBackground && _cutout != null ? _cutout!.image : _original;

  bool get _isCutout => _removeBackground && _cutout != null;

  List<EditorTool> get _tools => widget.isVideo
      ? const [
          EditorTool.trim,
          EditorTool.crop,
          EditorTool.text,
          EditorTool.emoji,
        ]
      : const [
          EditorTool.crop,
          EditorTool.text,
          EditorTool.background,
          EditorTool.emoji,
        ];

  @override
  void initState() {
    super.initState();
    _captionText.text = _caption.text;
    _captionText.addListener(() {
      if (_captionText.text != _caption.text) {
        setState(() => _caption = _caption.copyWith(text: _captionText.text));
      }
    });
    widget.isVideo ? _loadVideo() : _loadPhoto();
  }

  Future<void> _loadPhoto() async {
    try {
      final png = await normalizePhoto(widget.path);
      final image = await _decode(png);
      Cutout? cutout;
      if (widget.recipe?.cutout case final path?) {
        final base = await _decode(await File(path).readAsBytes());
        cutout = Cutout(original: image, base: base);
      }
      if (!mounted) {
        cutout?.dispose();
        return image.dispose();
      }
      setState(() {
        _photoPng = png;
        _original = image;
        _cutout = cutout;
        _removeBackground = cutout != null;
      });
      _opened = _settings();
    } on Object catch (error) {
      debugPrint('Editor could not read photo: $error');
      if (mounted) setState(() => _failed = true);
    }
  }

  static Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  Future<void> _loadVideo() async {
    final video = VideoPlayerController.file(File(widget.path));
    try {
      await video.initialize();
    } on Object catch (error) {
      debugPrint('Editor could not open video: $error');
      await video.dispose();
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) return video.dispose();
    _length = video.value.duration;
    final recipe = widget.recipe;
    if (recipe != null && recipe.length > Duration.zero) {
      _start = recipe.start < _length ? recipe.start : Duration.zero;
      final end = _start + recipe.length;
      _end = end < _length ? end : _length;
    } else {
      _end = _length > StickerEncoder.maxClip
          ? StickerEncoder.maxClip
          : _length;
    }
    await video.setVolume(_sound ? 1 : 0);
    video.addListener(_keepInRange);
    setState(() => _video = video);
    _opened = _settings();
    await _restartPlayback();
    final strip = await widget.encoder.filmstrip(widget.path, _length);
    if (mounted) setState(() => _strip = strip);
  }

  /// Plays only the picked part, looping, at the speed the sticker will have.
  void _keepInRange() {
    final video = _video;
    if (video == null || !video.value.isInitialized || _scrubbing) return;
    final at = video.value.position;
    if (at >= _end || video.value.isCompleted) {
      video.seekTo(_start);
      if (!video.value.isPlaying) video.play();
    }
    // Repaint the playhead.
    if (mounted && _tool == EditorTool.trim) setState(() {});
  }

  Future<void> _restartPlayback() async {
    final video = _video;
    if (video == null) return;
    final still = MediaQuery.disableAnimationsOf(context);
    await video.setPlaybackSpeed(StickerEncoder.speedFor(_end - _start));
    await video.seekTo(_start);
    if (!still) await video.play();
  }

  /// Shows the exact frame under the finger while a trim handle moves.
  /// Seeks one at a time and skips to the latest, so it keeps up.
  Future<void> _scrubTo(Duration at) async {
    final video = _video;
    if (video == null) return;
    _pendingSeek = at;
    if (_seeking) return;
    _seeking = true;
    while (_pendingSeek != null) {
      final next = _pendingSeek!;
      _pendingSeek = null;
      await video.seekTo(next);
    }
    _seeking = false;
  }

  Future<void> _toggleSound() async {
    setState(() => _sound = !_sound);
    await _video?.setVolume(_sound ? 1 : 0);
  }

  Future<void> _togglePlay() async {
    final video = _video;
    if (video == null) return;
    if (video.value.isPlaying) {
      await video.pause();
    } else {
      final at = video.value.position;
      if (at < _start || at >= _end) await video.seekTo(_start);
      await video.play();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _captionText.dispose();
    _cutout?.dispose();
    _original?.dispose();
    _video?.removeListener(_keepInRange);
    _video?.dispose();
    super.dispose();
  }

  Size? get _pictureSize {
    if (_original case final p?) {
      return Size(p.width.toDouble(), p.height.toDouble());
    }
    final video = _video;
    if (video != null && video.value.isInitialized) return video.value.size;
    return null;
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setRemoveBackground(bool on) async {
    if (!on) {
      setState(() {
        _removeBackground = false;
        _brushing = false;
      });
      return;
    }
    if (_cutout == null) {
      final png = _photoPng;
      final original = _original;
      if (png == null || original == null || _removing) return;
      setState(() => _removing = true);
      final l = L10n.of(context);
      try {
        final base = await _decode(await widget.remover.cutOut(png));
        if (!mounted) return base.dispose();
        _cutout = Cutout(original: original, base: base);
      } on CutoutException catch (e) {
        if (mounted) {
          _say(switch (e.problem) {
            CutoutProblem.notReady => l.cutoutNotReady,
            CutoutProblem.noSubject => l.cutoutNoSubject,
            CutoutProblem.unsupported => l.cutoutUnsupported,
          });
        }
        return;
      } finally {
        if (mounted) setState(() => _removing = false);
      }
    }
    HapticFeedback.lightImpact();
    setState(() => _removeBackground = true);
  }

  // ---- Gestures on the picture ---------------------------------------------

  /// A point on the preview, in the photo's own pixels.
  Offset _toPhoto(Offset point, double side) {
    final picture = _pictureSize!;
    final rect = _framing.rectFor(picture, side);
    // Undo the turn and mirror the preview applies.
    var p = point - rect.center;
    final a = -_framing.turns * math.pi / 2;
    p = Offset(
      p.dx * math.cos(a) - p.dy * math.sin(a),
      p.dx * math.sin(a) + p.dy * math.cos(a),
    );
    if (_framing.flip) p = Offset(-p.dx, p.dy);
    final k =
        math.max(picture.width, picture.height) /
        math.max(rect.width, rect.height);
    return p * k + Offset(picture.width / 2, picture.height / 2);
  }

  void _onScaleStart(ScaleStartDetails d, double side) {
    _focal = d.localFocalPoint;
    _baseFraming = _framing;
    _baseCaption = _caption;
    final cutout = _cutout;
    if (_brushing && cutout != null) {
      final rect = _framing.rectFor(_pictureSize!, side);
      final k =
          math.max(_original!.width, _original!.height) /
          math.max(rect.width, rect.height);
      cutout.begin(BrushStroke(erase: _erasing, radius: _brush * side * k));
      setState(() => cutout.extend(_toPhoto(d.localFocalPoint, side)));
    } else {
      setState(() => _dragging = true);
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails d, double side) {
    final moved = (d.localFocalPoint - _focal) / side;
    if (_brushing) {
      if (d.pointerCount > 1) return;
      setState(() => _cutout?.extend(_toPhoto(d.localFocalPoint, side)));
      return;
    }
    switch (_tool) {
      case EditorTool.text:
        if (_caption.isEmpty) return;
        setState(() {
          _caption = _caption.copyWith(
            center: Offset(
              (_baseCaption.center.dx + moved.dx).clamp(0.0, 1.0),
              (_baseCaption.center.dy + moved.dy).clamp(0.0, 1.0),
            ),
            scale: (_baseCaption.scale * d.scale).clamp(
              Caption.minScale,
              Caption.maxScale,
            ),
            angle: _snapAngle(_baseCaption.angle + d.rotation),
          );
        });
      case EditorTool.crop:
      case EditorTool.trim:
        setState(() {
          _framing = _framing.copyWith(
            scale: (_baseFraming.scale * d.scale).clamp(
              Framing.minScale,
              Framing.maxScale,
            ),
            offset: Offset(
              (_baseFraming.offset.dx + moved.dx).clamp(-1.0, 1.0),
              (_baseFraming.offset.dy + moved.dy).clamp(-1.0, 1.0),
            ),
          );
        });
      case EditorTool.background:
      case EditorTool.emoji:
        break;
    }
  }

  void _onScaleEnd(ScaleEndDetails _) {
    if (_dragging) setState(() => _dragging = false);
  }

  /// Settles onto level when close, so straight is easy to hit.
  static double _snapAngle(double angle) {
    final turns = angle / (2 * math.pi);
    final off = (turns - turns.round()) * 2 * math.pi;
    return off.abs() < 0.06 ? turns.round() * 2 * math.pi : angle;
  }

  // ---- Crop actions -------------------------------------------------------

  void _rotate() {
    HapticFeedback.selectionClick();
    setState(
      () => _framing = _framing.copyWith(turns: (_framing.turns + 1) % 4),
    );
  }

  void _flip() {
    HapticFeedback.selectionClick();
    setState(() => _framing = _framing.copyWith(flip: !_framing.flip));
  }

  void _fit() => setState(
    () => _framing = _framing.copyWith(scale: 1, offset: Offset.zero),
  );

  void _fill() {
    final size = _pictureSize;
    if (size == null) return;
    setState(
      () => _framing = _framing.copyWith(
        scale: _framing.fillScale(size),
        offset: Offset.zero,
      ),
    );
  }

  // ---- Making the sticker -------------------------------------------------

  Future<Uint8List> _renderPhoto(int size) => renderSticker(
    size: size,
    picture: _picture,
    framing: _framing,
    caption: _caption,
    border: _border,
    cutout: _isCutout,
  );

  /// The first frame of the pick, framed and captioned.
  Future<Uint8List> _renderClipStill(int size) async {
    final file = await widget.encoder.frameAt(widget.path, _start);
    if (file == null) throw StateError('No frame at $_start');
    final image = await _decode(await file.readAsBytes());
    await file.delete();
    try {
      return await renderSticker(
        size: size,
        picture: image,
        framing: _framing,
        caption: _caption,
      );
    } finally {
      image.dispose();
    }
  }

  /// Writes [bytes] to a new temporary file; the pack takes it over.
  static Future<String> _temp(Uint8List bytes, String ext) async {
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/recipe_${DateTime.now().microsecondsSinceEpoch}.$ext',
    );
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<StickerRecipe?> _photoRecipe() async {
    final png = _photoPng;
    if (png == null) return null;
    String? cutout;
    if (_isCutout) {
      final data = await _cutout!.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (data != null) cutout = await _temp(data.buffer.asUint8List(), 'png');
    }
    return StickerRecipe(
      video: false,
      source: await _temp(png, 'png'),
      framing: _framing,
      caption: _caption,
      border: _border,
      cutout: cutout,
    );
  }

  Future<void> _make() async {
    final size = _pictureSize;
    if (size == null || _making) return;
    setState(() => _making = true);
    try {
      final EditedSticker result;
      if (_original != null) {
        result = EditedPhoto(
          await _renderPhoto(512),
          emojis: [..._emojis],
          recipe: await _photoRecipe(),
        );
      } else {
        await _video?.pause();
        result = EditedClip(
          ClipEdit(
            path: widget.path,
            start: _start,
            length: _end - _start,
            pictureSize: size,
            framing: _framing,
            overlayPng: _caption.isEmpty
                ? null
                : await renderSticker(
                    size: 512,
                    framing: _framing,
                    caption: _caption,
                  ),
            thumbnailPng: await _renderClipStill(96),
            keepSound: _sound,
          ),
          emojis: [..._emojis],
          recipe: StickerRecipe(
            video: true,
            source: widget.path,
            framing: _framing,
            caption: _caption,
            start: _start,
            length: _end - _start,
            sound: _sound,
          ),
        );
      }
      if (mounted) Navigator.of(context).pop(result);
    } on Object catch (error) {
      debugPrint('Editor could not finish: $error');
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _making = false);
    }
  }

  Future<void> _previewInChat() async {
    final Uint8List png;
    try {
      png = _original != null
          ? await _renderPhoto(320)
          : await _renderClipStill(320);
    } on Object catch (error) {
      debugPrint('Chat preview failed: $error');
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => ChatPreview(png: png),
    );
  }

  /// Asks before throwing away edits; true when it's fine to leave.
  Future<bool> _confirmDiscard() async {
    if (!_changed || _making) return !_making;
    final l = L10n.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.discardTitle),
        content: Text(l.discardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.keepEditing),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l.discard),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  Future<void> _close() async {
    if (await _confirmDiscard() && mounted) Navigator.of(context).pop();
  }

  // ---- Layout -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final size = _pictureSize;
    final ready = size != null && !_failed;

    return PopScope(
      canPop: !_changed && !_making,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(LucideIcons.x),
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: _close,
          ),
          title: Text(l.editTitle),
          actions: [
            if (ready && !_brushing) ...[
              IconButton(
                icon: const Icon(LucideIcons.messageCircle),
                tooltip: l.chatPreview,
                onPressed: _making ? null : _previewInChat,
              ),
              // Up here, away from the tools, so it is never hit by mistake.
              Padding(
                padding: const EdgeInsetsDirectional.only(end: Space.s),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: Space.m),
                  ),
                  onPressed: _making ? null : _make,
                  child: _making
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l.makeSticker),
                ),
              ),
            ],
          ],
        ),
        body: _failed
            ? Padding(
                padding: const EdgeInsets.all(Space.l),
                child: Text(l.problemUnreadable, style: text.bodyLarge),
              )
            : size == null
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Column(
                  children: [
                    Expanded(child: _frame(size)),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Space.l,
                        Space.xs,
                        Space.l,
                        Space.s,
                      ),
                      child: Text(
                        _hint(l),
                        textAlign: TextAlign.center,
                        style: text.bodySmall?.copyWith(color: palette.slate),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 560,
                        maxHeight: MediaQuery.sizeOf(context).height * 0.42,
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.l,
                        ),
                        child: AnimatedSwitcher(
                          duration: Motion.small,
                          child: KeyedSubtree(
                            key: ValueKey((_tool, _brushing)),
                            child: _brushing
                                ? _brushControls(l)
                                : _panel(l, text, palette),
                          ),
                        ),
                      ),
                    ),
                    if (!_brushing) ...[
                      const SizedBox(height: Space.s),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Space.s,
                          ),
                          child: Row(
                            children: [
                              for (final tool in _tools)
                                ToolTab(
                                  icon: _toolIcon(tool),
                                  label: _toolLabel(l, tool),
                                  selected: tool == _tool,
                                  onTap: () => setState(() => _tool = tool),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.s),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  String _hint(L10n l) {
    if (_brushing) return l.brushHint;
    return switch (_tool) {
      EditorTool.trim => l.trimHint,
      EditorTool.crop => l.cropHint,
      EditorTool.text => _caption.isEmpty ? l.textEmptyHint : l.textHint,
      EditorTool.background => l.backgroundHint,
      EditorTool.emoji => l.emojiNote,
    };
  }

  static IconData _toolIcon(EditorTool tool) => switch (tool) {
    EditorTool.trim => LucideIcons.scissors,
    EditorTool.crop => LucideIcons.crop,
    EditorTool.text => LucideIcons.type,
    EditorTool.background => LucideIcons.wandSparkles,
    EditorTool.emoji => LucideIcons.smilePlus,
  };

  static String _toolLabel(L10n l, EditorTool tool) => switch (tool) {
    EditorTool.trim => l.toolTrim,
    EditorTool.crop => l.toolCrop,
    EditorTool.text => l.toolText,
    EditorTool.background => l.toolBackground,
    EditorTool.emoji => l.emojiTitle,
  };

  Widget _frame(Size picture) {
    final video = _video;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.max(
          120.0,
          math.min(
            math.min(constraints.maxWidth - Space.l * 2, constraints.maxHeight),
            520.0,
          ),
        );
        final rect = _framing.rectFor(picture, side);
        final movable =
            _brushing ||
            _tool == EditorTool.crop ||
            _tool == EditorTool.trim ||
            (_tool == EditorTool.text && !_caption.isEmpty);
        return Center(
          child: GestureDetector(
            onScaleStart: movable ? (d) => _onScaleStart(d, side) : null,
            onScaleUpdate: movable ? (d) => _onScaleUpdate(d, side) : null,
            onScaleEnd: movable ? _onScaleEnd : null,
            onTap: video != null && !_brushing ? _togglePlay : null,
            onDoubleTap: video == null && _tool == EditorTool.crop && !_brushing
                ? _fit
                : null,
            child: ClipRRect(
              borderRadius: Radii.sheet,
              child: SizedBox.square(
                dimension: side,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: _brushing
                          ? const Checkerboard()
                          : ColoredBox(color: widget.sheet.fill),
                    ),
                    if (video != null)
                      Positioned.fromRect(
                        rect: rect,
                        child: RotatedBox(
                          quarterTurns: _framing.turns,
                          child: Transform.flip(
                            flipX: _framing.flip,
                            child: VideoPlayer(video),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: CustomPaint(
                        painter: StickerPainter(
                          picture: _picture,
                          framing: _framing,
                          caption: _brushing ? const Caption() : _caption,
                          border: _border && _original != null && !_brushing,
                          cutout: _isCutout,
                          version: _cutout?.image.hashCode ?? 0,
                        ),
                      ),
                    ),
                    if (_tool == EditorTool.crop && !_brushing)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: _dragging ? 1 : 0.55,
                            duration: Motion.small,
                            child: const CustomPaint(painter: GridPainter()),
                          ),
                        ),
                      ),
                    if (_tool == EditorTool.text && !_brushing)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: CaptionFramePainter(
                              _caption,
                              widget.sheet.ink,
                            ),
                          ),
                        ),
                      ),
                    if (video != null && !_brushing) ...[
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Center(
                            child: AnimatedOpacity(
                              opacity: video.value.isPlaying ? 0 : 1,
                              duration: Motion.small,
                              child: const _OverlayDisc(
                                icon: LucideIcons.play,
                                size: 64,
                              ),
                            ),
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        top: Space.xs,
                        end: Space.xs,
                        child: Semantics(
                          button: true,
                          label: _sound
                              ? L10n.of(context).muteSound
                              : L10n.of(context).playSound,
                          excludeSemantics: true,
                          child: GestureDetector(
                            onTap: _toggleSound,
                            behavior: HitTestBehavior.opaque,
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: _OverlayDisc(
                                icon: _sound
                                    ? LucideIcons.volume2
                                    : LucideIcons.volumeX,
                                size: 40,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (_removing)
                      Positioned.fill(
                        child: ColoredBox(
                          color: Colors.black26,
                          child: Center(
                            child: Semantics(
                              label: L10n.of(context).removingBackground,
                              child: const CircularProgressIndicator(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _panel(L10n l, TextTheme text, Palette palette) => switch (_tool) {
    EditorTool.trim => _trim(l, text, palette),
    EditorTool.crop => _cropControls(l),
    EditorTool.text => _captionControls(l, palette),
    EditorTool.background => _backgroundControls(l, text),
    EditorTool.emoji => EmojiPicker(
      picked: _emojis,
      highlight: widget.sheet.fill,
      onChanged: (v) => setState(() => _emojis = v),
    ),
  };

  Widget _cropControls(L10n l) {
    final minLog = math.log(Framing.minScale);
    final maxLog = math.log(Framing.maxScale);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ToolButton(
              icon: LucideIcons.rotateCw,
              label: l.cropRotate,
              onTap: _rotate,
            ),
            ToolButton(
              icon: LucideIcons.flipHorizontal2,
              label: l.cropFlip,
              active: _framing.flip,
              onTap: _flip,
            ),
            ToolButton(icon: LucideIcons.shrink, label: l.cropFit, onTap: _fit),
            ToolButton(
              icon: LucideIcons.expand,
              label: l.cropFill,
              onTap: _fill,
            ),
          ],
        ),
        const SizedBox(height: Space.s),
        LabeledSlider(
          label: l.cropZoom,
          value: math.log(_framing.scale),
          min: minLog,
          max: maxLog,
          readout: '${(_framing.scale * 100).round()}%',
          leading: const Icon(LucideIcons.zoomOut, size: 18),
          trailing: const Icon(LucideIcons.zoomIn, size: 18),
          onChanged: (v) =>
              setState(() => _framing = _framing.copyWith(scale: math.exp(v))),
        ),
      ],
    );
  }

  Widget _captionControls(L10n l, Palette palette) {
    final degrees = (_caption.angle * 180 / math.pi).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _captionText,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(40)],
          decoration: InputDecoration(
            hintText: l.captionHint,
            prefixIcon: const Icon(LucideIcons.type),
            suffixIcon: _caption.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(LucideIcons.x),
                    tooltip: l.captionClear,
                    onPressed: _captionText.clear,
                  ),
          ),
        ),
        const SizedBox(height: Space.xs),
        Semantics(
          label: l.captionColor,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < captionFills.length; i++)
                  ColorDot(
                    color: captionFills[i],
                    selected: _caption.color == i,
                    ring: palette.ink,
                    onTap: () =>
                        setState(() => _caption = _caption.copyWith(color: i)),
                  ),
              ],
            ),
          ),
        ),
        if (!_caption.isEmpty) ...[
          LabeledSlider(
            label: l.captionSize,
            value: _caption.scale,
            min: Caption.minScale,
            max: Caption.maxScale,
            readout: '${(_caption.scale * 100).round()}%',
            onChanged: (v) =>
                setState(() => _caption = _caption.copyWith(scale: v)),
          ),
          LabeledSlider(
            label: l.captionAngle,
            value: _normalized(_caption.angle),
            min: -math.pi,
            max: math.pi,
            readout: '$degrees°',
            trailing: IconButton(
              icon: const Icon(LucideIcons.rotateCcw, size: 18),
              tooltip: l.captionStraighten,
              onPressed: () =>
                  setState(() => _caption = _caption.copyWith(angle: 0)),
            ),
            onChanged: (v) => setState(
              () => _caption = _caption.copyWith(angle: _snapAngle(v)),
            ),
          ),
        ],
      ],
    );
  }

  /// The same angle, between -π and π.
  static double _normalized(double angle) {
    final turns = angle / (2 * math.pi);
    return (turns - turns.round()) * 2 * math.pi;
  }

  Widget _backgroundControls(L10n l, TextTheme text) {
    return Column(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.removeBackground, style: text.titleMedium),
          subtitle: Text(l.removeBackgroundNote, style: text.bodySmall),
          value: _removeBackground,
          onChanged: _removing ? null : _setRemoveBackground,
        ),
        if (_isCutout)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(LucideIcons.brush, size: 18),
              label: Text(l.touchUp),
              onPressed: () => setState(() => _brushing = true),
            ),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.whiteBorder, style: text.titleMedium),
          value: _border,
          onChanged: (v) => setState(() => _border = v),
        ),
      ],
    );
  }

  Widget _brushControls(L10n l) {
    final cutout = _cutout!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(
              value: true,
              icon: const Icon(LucideIcons.eraser, size: 18),
              label: Text(l.brushErase),
            ),
            ButtonSegment(
              value: false,
              icon: const Icon(LucideIcons.brush, size: 18),
              label: Text(l.brushRestore),
            ),
          ],
          selected: {_erasing},
          onSelectionChanged: (v) => setState(() => _erasing = v.first),
        ),
        const SizedBox(height: Space.s),
        LabeledSlider(
          label: l.brushSize,
          value: _brush,
          min: 0.015,
          max: 0.12,
          readout: '${(_brush * 100).round()}',
          onChanged: (v) => setState(() => _brush = v),
        ),
        const SizedBox(height: Space.s),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: const Icon(LucideIcons.undo2, size: 18),
                label: Text(l.undo),
                onPressed: cutout.canUndo ? () => setState(cutout.undo) : null,
              ),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () => setState(() => _brushing = false),
                child: Text(l.done),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.m),
      ],
    );
  }

  Widget _trim(L10n l, TextTheme text, Palette palette) {
    final picked = _end - _start;
    final speed = StickerEncoder.speedFor(picked);
    String clock(Duration d) =>
        '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}'
        '.${(d.inMilliseconds % 1000 ~/ 100)}';
    final totalMs = math.max(_length.inMilliseconds, 1).toDouble();
    final maxMs = StickerEncoder.maxPick.inMilliseconds.toDouble();
    final minMs = math.min(500.0, totalMs);
    final at = _video?.value.position ?? _start;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Time runs left to right in both languages, like the video itself.
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: Radii.control,
                child: SizedBox(
                  height: 56,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _strip == null
                          ? ColoredBox(color: palette.line)
                          : Image.file(_strip!, fit: BoxFit.fill),
                      // Dims what is left out of the sticker.
                      LayoutBuilder(
                        builder: (context, c) {
                          final w = c.maxWidth;
                          final left = w * _start.inMilliseconds / totalMs;
                          final right = w * _end.inMilliseconds / totalMs;
                          final head = w * at.inMilliseconds / totalMs;
                          return Stack(
                            children: [
                              Positioned(
                                left: 0,
                                width: left,
                                top: 0,
                                bottom: 0,
                                child: const ColoredBox(color: Colors.black54),
                              ),
                              Positioned(
                                left: right,
                                right: 0,
                                top: 0,
                                bottom: 0,
                                child: const ColoredBox(color: Colors.black54),
                              ),
                              Positioned(
                                left: left,
                                width: math.max(0, right - left),
                                top: 0,
                                bottom: 0,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: head.clamp(0, w - 2),
                                width: 2,
                                top: 0,
                                bottom: 0,
                                child: const ColoredBox(color: Colors.white),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              RangeSlider(
                values: RangeValues(
                  _start.inMilliseconds.toDouble(),
                  _end.inMilliseconds.toDouble(),
                ),
                max: totalMs,
                onChangeStart: (_) {
                  _scrubbing = true;
                  _video?.pause();
                },
                onChanged: (v) {
                  var start = v.start;
                  var end = v.end;
                  // Keep the pick between half a second and the 4x limit,
                  // moving whichever end the user isn't holding.
                  final movedStart = start != _start.inMilliseconds.toDouble();
                  if (end - start > maxMs) {
                    movedStart ? end = start + maxMs : start = end - maxMs;
                  }
                  if (end - start < minMs) {
                    movedStart
                        ? start = math.max(0, end - minMs)
                        : end = math.min(totalMs, start + minMs);
                  }
                  setState(() {
                    _start = Duration(milliseconds: start.round());
                    _end = Duration(milliseconds: end.round());
                  });
                  // Show the frame the moving handle is on, right away.
                  _scrubTo(movedStart ? _start : _end);
                },
                onChangeEnd: (_) {
                  _scrubbing = false;
                  _restartPlayback();
                },
              ),
              Row(
                children: [
                  Text(clock(_start), style: text.bodyMedium),
                  const Spacer(),
                  Text(
                    l.clipSeconds(
                      (picked.inMilliseconds / 1000).toStringAsFixed(1),
                    ),
                    style: text.titleSmall,
                  ),
                  const Spacer(),
                  Text(clock(_end), style: text.bodyMedium),
                ],
              ),
            ],
          ),
        ),
        if (speed > 1)
          EditorNote(
            icon: LucideIcons.gauge,
            text: l.clipSpeed(speed.toStringAsFixed(1)),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(_sound ? LucideIcons.volume2 : LucideIcons.volumeX),
          title: Text(l.stickerSound, style: text.titleMedium),
          subtitle: Text(
            _sound ? l.stickerSoundOn : l.stickerSoundOff,
            style: text.bodySmall,
          ),
          value: _sound,
          onChanged: (_) => _toggleSound(),
        ),
        const SizedBox(height: Space.s),
      ],
    );
  }
}

/// A dark see-through disc with a white icon, readable over any video.
class _OverlayDisc extends StatelessWidget {
  const _OverlayDisc({required this.icon, required this.size});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.45),
    );
  }
}
