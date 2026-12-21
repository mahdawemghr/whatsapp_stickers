import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart' hide Caption;

import '../../../data/services/background_remover.dart';
import '../../../data/services/sticker_encoder.dart';
import '../../../domain/models/sticker_edit.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/emoji_picker.dart';
import '../../core/sticker_tile.dart';
import '../../core/theme.dart';
import 'cutout.dart';
import 'sticker_painting.dart';

enum _Target { picture, caption, brush }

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
  });

  /// Off when editing a sticker that already has its border.
  final bool initialBorder;

  /// Emoji the sticker starts with, when editing one that exists.
  final List<String> initialEmojis;

  final String path;
  final bool isVideo;
  final StickerEncoder encoder;
  final BackgroundRemover remover;
  final SheetColor sheet;

  @override
  State<StickerEditorScreen> createState() => _StickerEditorScreenState();
}

class _StickerEditorScreenState extends State<StickerEditorScreen> {
  final _captionText = TextEditingController();
  Framing _framing = const Framing();
  Caption _caption = const Caption();
  late var _emojis = widget.initialEmojis;
  late bool _border = widget.initialBorder;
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

  // Gesture start values.
  _Target _target = _Target.picture;
  Framing _baseFraming = const Framing();
  Caption _baseCaption = const Caption();
  Offset _focal = Offset.zero;

  ui.Image? get _picture =>
      _removeBackground && _cutout != null ? _cutout!.image : _original;

  @override
  void initState() {
    super.initState();
    _captionText.addListener(
      () =>
          setState(() => _caption = _caption.copyWith(text: _captionText.text)),
    );
    widget.isVideo ? _loadVideo() : _loadPhoto();
  }

  Future<void> _loadPhoto() async {
    try {
      final png = await normalizePhoto(widget.path);
      final image = await _decode(png);
      if (!mounted) return image.dispose();
      setState(() {
        _photoPng = png;
        _original = image;
      });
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
    _end = _length > StickerEncoder.maxClip ? StickerEncoder.maxClip : _length;
    await video.setVolume(0);
    video.addListener(_keepInRange);
    setState(() => _video = video);
    await _restartPlayback();
    final strip = await widget.encoder.filmstrip(widget.path, _length);
    if (mounted) setState(() => _strip = strip);
  }

  /// Plays only the picked part, looping, at the speed the sticker will have.
  void _keepInRange() {
    final video = _video;
    if (video == null || !video.value.isInitialized) return;
    final at = video.value.position;
    if (at >= _end || video.value.isCompleted) {
      video.seekTo(_start);
      if (!video.value.isPlaying) video.play();
    }
  }

  Future<void> _restartPlayback() async {
    final video = _video;
    if (video == null) return;
    final still = MediaQuery.disableAnimationsOf(context);
    await video.setPlaybackSpeed(StickerEncoder.speedFor(_end - _start));
    await video.seekTo(_start);
    if (!still) await video.play();
  }

  @override
  void dispose() {
    _captionText.dispose();
    _original?.dispose();
    _cutout?.dispose();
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

  /// A point on the preview, in the photo's own pixels.
  Offset _toPhoto(Offset point, double side) {
    final rect = _framing.rectFor(_pictureSize!, side);
    return (point - rect.topLeft) * (_original!.width / rect.width);
  }

  void _onScaleStart(ScaleStartDetails d, double side) {
    _focal = d.localFocalPoint;
    _baseFraming = _framing;
    _baseCaption = _caption;
    final cutout = _cutout;
    if (_brushing && cutout != null) {
      _target = _Target.brush;
      final rect = _framing.rectFor(_pictureSize!, side);
      cutout.begin(
        BrushStroke(
          erase: _erasing,
          radius: _brush * side * _original!.width / rect.width,
        ),
      );
      setState(() => cutout.extend(_toPhoto(d.localFocalPoint, side)));
    } else if (captionHit(_caption, side, d.localFocalPoint)) {
      _target = _Target.caption;
    } else {
      _target = _Target.picture;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails d, double side) {
    final moved = (d.localFocalPoint - _focal) / side;
    switch (_target) {
      case _Target.brush:
        if (d.pointerCount > 1) return;
        setState(() => _cutout?.extend(_toPhoto(d.localFocalPoint, side)));
      case _Target.caption:
        var angle = _baseCaption.angle + d.rotation;
        // Settle onto level when close, so straight is easy to hit.
        final turns = angle / (2 * math.pi);
        if ((turns - turns.round()).abs() * 2 * math.pi < 0.06) {
          angle = turns.round() * 2 * math.pi;
        }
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
            angle: angle,
          );
        });
      case _Target.picture:
        setState(() {
          _framing = Framing(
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
    }
  }

  bool get _isCutout => _removeBackground && _cutout != null;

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

  Future<void> _make() async {
    final size = _pictureSize;
    if (size == null || _making) return;
    setState(() => _making = true);
    try {
      final EditedSticker result;
      if (_original != null) {
        result = EditedPhoto(await _renderPhoto(512), emojis: [..._emojis]);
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
          ),
          emojis: [..._emojis],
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
      builder: (context) => _ChatPreview(png: png),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final size = _pictureSize;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.x),
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(l.editTitle),
        actions: [
          if (size != null && !_failed)
            IconButton(
              icon: const Icon(LucideIcons.messageCircle),
              tooltip: l.chatPreview,
              onPressed: _previewInChat,
            ),
        ],
      ),
      body: _failed
          ? Padding(
              padding: const EdgeInsets.all(Space.l),
              child: Text(l.problemUnreadable, style: text.bodyLarge),
            )
          : size == null
          ? const Center(child: CircularProgressIndicator())
          : ContentWidth(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Space.l,
                  Space.s,
                  Space.l,
                  Space.xl,
                ),
                children: [
                  _frame(size),
                  const SizedBox(height: Space.s),
                  Text(
                    _brushing ? l.brushHint : l.editHint,
                    textAlign: TextAlign.center,
                    style: text.bodySmall?.copyWith(color: palette.slate),
                  ),
                  if (_brushing) ...[
                    const SizedBox(height: Space.m),
                    _brushControls(l),
                  ] else ...[
                    if (_video != null) ...[
                      const SizedBox(height: Space.l),
                      _trim(l, text, palette),
                    ],
                    const SizedBox(height: Space.l),
                    _captionControls(l, palette),
                    if (_original != null) ...[
                      const SizedBox(height: Space.s),
                      _photoControls(l, text),
                    ],
                    const SizedBox(height: Space.l),
                    _emojiControls(l, text, palette),
                  ],
                ],
              ),
            ),
      bottomNavigationBar: _failed || size == null || _brushing
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(
                Space.l,
                Space.s,
                Space.l,
                Space.l,
              ),
              child: ContentWidth(
                child: FilledButton(
                  onPressed: _making ? null : _make,
                  child: _making
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l.makeSticker),
                ),
              ),
            ),
    );
  }

  Widget _frame(Size picture) {
    final video = _video;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, 420.0);
        return Center(
          child: GestureDetector(
            onScaleStart: (d) => _onScaleStart(d, side),
            onScaleUpdate: (d) => _onScaleUpdate(d, side),
            onDoubleTap: _brushing
                ? null
                : () => setState(() => _framing = const Framing()),
            child: ClipRRect(
              borderRadius: Radii.sheet,
              child: SizedBox.square(
                dimension: side,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: _brushing
                          ? const _Checkerboard()
                          : ColoredBox(color: widget.sheet.fill),
                    ),
                    if (video != null)
                      Positioned.fromRect(
                        rect: _framing.rectFor(picture, side),
                        child: VideoPlayer(video),
                      ),
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _StickerPainter(
                          picture: _picture,
                          framing: _framing,
                          caption: _brushing ? const Caption() : _caption,
                          border: _border && _original != null && !_brushing,
                          cutout: _isCutout,
                          version: _cutout?.image.hashCode ?? 0,
                        ),
                      ),
                    ),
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

  Widget _trim(L10n l, TextTheme text, Palette palette) {
    final picked = _end - _start;
    final speed = StickerEncoder.speedFor(picked);
    String clock(Duration d) =>
        '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    final totalMs = math.max(_length.inMilliseconds, 1).toDouble();
    final maxMs = StickerEncoder.maxPick.inMilliseconds.toDouble();
    final minMs = math.min(500.0, totalMs);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.trimTitle, style: text.titleMedium),
        const SizedBox(height: Space.s),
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
                  child: _strip == null
                      ? ColoredBox(color: palette.line)
                      : Image.file(_strip!, fit: BoxFit.fill),
                ),
              ),
              RangeSlider(
                values: RangeValues(
                  _start.inMilliseconds.toDouble(),
                  _end.inMilliseconds.toDouble(),
                ),
                max: totalMs,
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
                },
                onChangeEnd: (_) => _restartPlayback(),
              ),
              Row(
                children: [
                  Text(
                    '${clock(_start)} – ${clock(_end)}',
                    style: text.bodyMedium,
                  ),
                  const Spacer(),
                  Text(
                    l.clipSeconds(
                      (picked.inMilliseconds / 1000).toStringAsFixed(1),
                    ),
                    style: text.bodyMedium?.copyWith(color: palette.slate),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.s),
        if (speed > 1)
          _Note(
            icon: LucideIcons.gauge,
            text: l.clipSpeed(speed.toStringAsFixed(1)),
          ),
        _Note(icon: LucideIcons.volumeX, text: l.silentNote),
      ],
    );
  }

  Widget _captionControls(L10n l, Palette palette) {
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
          ),
        ),
        const SizedBox(height: Space.s),
        Semantics(
          label: l.captionColor,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < captionFills.length; i++)
                  _ColorDot(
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
      ],
    );
  }

  Widget _photoControls(L10n l, TextTheme text) {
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
        Row(
          children: [
            const Icon(LucideIcons.circle, size: 12),
            Expanded(
              child: Slider(
                value: _brush,
                min: 0.015,
                max: 0.12,
                label: l.brushSize,
                semanticFormatterCallback: (_) => l.brushSize,
                onChanged: (v) => setState(() => _brush = v),
              ),
            ),
            const Icon(LucideIcons.circle, size: 24),
          ],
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
      ],
    );
  }

  Widget _emojiControls(L10n l, TextTheme text, Palette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.emojiTitle, style: text.titleMedium),
        const SizedBox(height: Space.xs),
        Text(
          l.emojiNote,
          style: text.bodySmall?.copyWith(color: palette.slate),
        ),
        const SizedBox(height: Space.s),
        EmojiPicker(
          picked: _emojis,
          highlight: widget.sheet.fill,
          onChanged: (v) => setState(() => _emojis = v),
        ),
      ],
    );
  }
}

class _StickerPainter extends CustomPainter {
  _StickerPainter({
    required this.picture,
    required this.framing,
    required this.caption,
    required this.border,
    required this.cutout,
    required this.version,
  });

  final ui.Image? picture;
  final Framing framing;
  final Caption caption;
  final bool border;
  final bool cutout;

  /// Changes whenever the cut-out is touched up.
  final int version;

  @override
  void paint(Canvas canvas, Size size) => paintSticker(
    canvas,
    size.shortestSide,
    picture: picture,
    framing: framing,
    caption: caption,
    border: border,
    cutout: cutout,
  );

  @override
  bool shouldRepaint(_StickerPainter old) =>
      old.picture != picture ||
      old.framing != framing ||
      old.caption != caption ||
      old.border != border ||
      old.cutout != cutout ||
      old.version != version;
}

/// Shows what is see-through while touching up a cut-out.
class _Checkerboard extends StatelessWidget {
  const _Checkerboard();

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _CheckerPainter());
}

class _CheckerPainter extends CustomPainter {
  const _CheckerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final grey = Paint()..color = const Color(0xFFE3E5EE);
    const cell = 16.0;
    for (var y = 0; y * cell < size.height; y++) {
      for (var x = (y % 2); x * cell < size.width; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), grey);
      }
    }
  }

  @override
  bool shouldRepaint(_CheckerPainter old) => false;
}

/// The sticker as it will sit in a WhatsApp chat, after a message bubble.
class _ChatPreview extends StatelessWidget {
  const _ChatPreview({required this.png});

  final Uint8List png;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final wall = dark ? const Color(0xFF0B141A) : const Color(0xFFEFE7DE);
    final bubble = dark ? const Color(0xFF005C4B) : const Color(0xFFD9FDD3);
    final ink = dark ? Colors.white : const Color(0xFF111B21);
    return ColoredBox(
      color: wall,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.l,
            Space.l,
            Space.l,
            Space.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  l.chatPreview,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: ink),
                ),
              ),
              const SizedBox(height: Space.l),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: bubble,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text(
                    l.chatSample,
                    style: TextStyle(color: ink, fontSize: 15),
                  ),
                ),
              ),
              const SizedBox(height: Space.s),
              // WhatsApp shows stickers about 160 dp wide, with no bubble.
              Image.memory(png, width: 160, height: 160),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    required this.ring,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final Color ring;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox.square(
          dimension: minTapTarget,
          child: Center(
            child: AnimatedContainer(
              duration: Motion.press,
              width: selected ? 34 : 28,
              height: selected ? 34 : 28,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? ring : ring.withValues(alpha: 0.25),
                  width: selected ? 3 : 1.5,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Space.xs),
      child: Row(
        children: [
          Icon(icon, size: 16, color: palette.slate),
          const SizedBox(width: Space.s),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: palette.slate),
            ),
          ),
        ],
      ),
    );
  }
}
