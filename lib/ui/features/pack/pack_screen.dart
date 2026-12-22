import 'package:flutter/material.dart';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../data/services/media_picker.dart';
import '../../../dependencies.dart';
import '../../../domain/models/failure.dart';
import '../../../domain/models/sticker_edit.dart';
import '../../../domain/models/sticker_pack.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/failure_text.dart';
import '../../core/sticker_tile.dart';
import '../../core/theme.dart';
import '../editor/editor_screen.dart';
import 'make_sticker_flow.dart';
import 'pack_view_model.dart';
import 'source_sheet.dart';
import 'sound_widgets.dart';
import 'sticker_view_screen.dart';

class PackScreen extends StatefulWidget {
  const PackScreen({
    super.key,
    required this.dependencies,
    required this.packId,
  });

  final Dependencies dependencies;
  final String packId;

  @override
  State<PackScreen> createState() => _PackScreenState();
}

class _PackScreenState extends State<PackScreen> {
  late final _viewModel = PackViewModel(
    dependencies: widget.dependencies,
    packId: widget.packId,
  );
  final _media = MediaPicker();

  /// Stickers already on screen when it opened; only newer ones pop in.
  late final Set<String> _initialIds = {
    for (final s in _viewModel.pack?.stickers ?? const <Sticker>[]) s.id,
  };

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _fail(Failure? failure) {
    if (failure != null && mounted) _show(failure.text(L10n.of(context)));
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addSticker(StickerKind? packKind) async {
    final source = await showSourceSheet(context, packKind: packKind);
    if (source == null || !mounted) return;
    final blocked = _viewModel.canTake(
      source.video ? StickerKind.animated : StickerKind.still,
    );
    if (blocked != null) return _fail(blocked);
    final l = L10n.of(context);
    final String? path;
    try {
      path = source.camera
          ? await _media.capture(video: source.video)
          : await _media.choose(
              video: source.video,
              title: source.video ? l.chooseVideoWith : l.choosePhotoWith,
            );
    } on PickException catch (error) {
      debugPrint('Picking failed: $error');
      if (!mounted) return;
      _show(switch (error.problem) {
        PickProblem.camera => l.cantOpenCamera,
        PickProblem.noApp => l.cantOpenGallery,
        PickProblem.wrongKind => source.video ? l.notAVideo : l.notAPicture,
        PickProblem.unreadable => l.cantOpenFiles,
      });
      return;
    }
    final file = path;
    if (file == null || !mounted) return;
    final isVideo = source.video;
    final pack = _viewModel.pack;
    if (pack == null) return;
    final sheet = SheetColor.forPack(pack);
    Future<EditedSticker?> openEditor({EditedSticker? previous}) =>
        Navigator.of(context).push<EditedSticker>(
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => StickerEditorScreen(
              // Editing again starts from the same source and settings.
              path: previous?.recipe?.source ?? file,
              isVideo: isVideo,
              encoder: _viewModel.encoder,
              remover: _viewModel.remover,
              sheet: sheet,
              initialEmojis: previous?.emojis ?? const ['😀'],
              recipe: previous?.recipe,
            ),
          ),
        );
    final edited = await openEditor();
    if (edited == null || !mounted) return;
    final result = await makeStickerFlow(
      context,
      _viewModel,
      edited,
      editAgain: (previous) => openEditor(previous: previous),
    );
    _fail(result.failure);
  }

  Future<void> _addToWhatsApp() async {
    final result = await _viewModel.addToWhatsApp();
    if (result.added) {
      HapticFeedback.mediumImpact();
      if (mounted) _show(L10n.of(context).addedToast);
    }
    _fail(result.failure);
  }

  Future<void> _rename(StickerPack pack) async {
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          _RenameSheet(initial: pack.name, sheet: SheetColor.forPack(pack)),
    );
    if (name != null && name.trim().isNotEmpty) await _viewModel.rename(name);
  }

  Future<void> _deletePack() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l = L10n.of(context);
        return AlertDialog(
          title: Text(l.deletePackTitle),
          content: Text(l.deletePackBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.keep),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
                minimumSize: const Size(96, minTapTarget),
              ),
              child: Text(l.delete),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    final failure = await _viewModel.deletePack();
    if (failure != null) return _fail(failure);
    if (mounted) Navigator.of(context).pop();
  }

  void _openSticker(int index) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) =>
            StickerViewScreen(viewModel: _viewModel, initialIndex: index),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final pack = _viewModel.pack;
        if (pack == null) return const _PackGone();
        final l = L10n.of(context);
        final sheet = SheetColor.forPack(pack);
        final ink = sheet.ink;
        final count = pack.stickers.length;
        final summary = pack.kind == StickerKind.animated
            ? l.packFillAnimated(count, PackRules.maxStickers)
            : l.packFill(count, PackRules.maxStickers);
        final lightInk = ink.computeLuminance() > 0.5;

        return Stack(
          children: [
            Positioned.fill(
              child: SheetBackdrop(
                packId: pack.id,
                color: sheet.fill,
                radius: 0,
              ),
            ),
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                foregroundColor: ink,
                systemOverlayStyle: lightInk
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark,
                actions: [
                  IconButton(
                    icon: const Icon(LucideIcons.pencil),
                    color: ink,
                    tooltip: l.renamePack,
                    onPressed: () => _rename(pack),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.trash2),
                    color: ink,
                    tooltip: l.deletePack,
                    onPressed: _deletePack,
                  ),
                  const SizedBox(width: Space.xs),
                ],
              ),
              body: ContentWidth(
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        Space.l,
                        Space.s,
                        Space.l,
                        Space.xl,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                pack.name,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: Display.title(
                                  ink,
                                  pack.name,
                                ).copyWith(fontSize: 38),
                              ),
                            ),
                            const SizedBox(height: Space.s),
                            Text(
                              summary,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontSize: 14,
                                    color: ink.withValues(alpha: 0.75),
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.m),
                      sliver: SliverGrid.extent(
                        maxCrossAxisExtent: 150,
                        mainAxisSpacing: Space.xs,
                        crossAxisSpacing: Space.xs,
                        children: [
                          for (final (i, sticker) in pack.stickers.indexed)
                            Slap(
                              key: ValueKey(sticker.id),
                              enabled: !_initialIds.contains(sticker.id),
                              child: Semantics(
                                button: true,
                                label: l.stickerSemantics(i + 1, count),
                                excludeSemantics: true,
                                child: Pressable(
                                  onTap: () => _openSticker(i),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Hero(
                                        tag: stickerHeroTag(sticker),
                                        child: DieCutSticker(
                                          file: _viewModel.stickerFile(sticker),
                                          angle: tiltFor(sticker.id),
                                        ),
                                      ),
                                      if (sticker.hasSound)
                                        const PositionedDirectional(
                                          end: 2,
                                          bottom: 2,
                                          child: SoundBadge(),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          if (!pack.isFull)
                            _AddSlot(
                              ink: ink,
                              busy: _viewModel.task == PackTask.makingSticker,
                              onTap: _viewModel.isBusy
                                  ? null
                                  : () => _addSticker(pack.kind),
                            ),
                        ],
                      ),
                    ),
                    const SliverPadding(
                      padding: EdgeInsets.only(bottom: Space.xl),
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: ContentWidth(
                child: _WhatsAppBar(
                  pack: pack,
                  sheet: sheet,
                  busy: _viewModel.task == PackTask.addingToWhatsApp,
                  inWhatsApp: _viewModel.isInWhatsApp,
                  onAdd: _viewModel.isBusy ? null : _addToWhatsApp,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PackGone extends StatelessWidget {
  const _PackGone();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Padding(
        padding: const EdgeInsets.all(Space.l),
        child: Text(
          L10n.of(context).packGone,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    );
  }
}

class _AddSlot extends StatelessWidget {
  const _AddSlot({required this.ink, required this.busy, required this.onTap});

  final Color ink;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Semantics(
      button: true,
      label: busy ? l.makingSticker : l.addSticker,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: DashedSlot(
          color: ink.withValues(alpha: 0.45),
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : Motion.small,
            child: busy
                ? SizedBox.square(
                    key: const ValueKey('busy'),
                    dimension: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: ink,
                    ),
                  )
                : Icon(
                    LucideIcons.plus,
                    key: const ValueKey('add'),
                    color: ink,
                    size: 30,
                  ),
          ),
        ),
      ),
    );
  }
}

class _WhatsAppBar extends StatelessWidget {
  const _WhatsAppBar({
    required this.pack,
    required this.sheet,
    required this.busy,
    required this.inWhatsApp,
    required this.onAdd,
  });

  final StickerPack pack;
  final SheetColor sheet;
  final bool busy;
  final bool inWhatsApp;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final missing = pack.missingForWhatsApp;
    final ink = sheet.ink;
    // The pill takes the sheet's ink; its label takes the sheet colour where
    // that reads well, else the dark ink.
    final label = ink.computeLuminance() > 0.5
        ? const Color(0xFF14163A)
        : sheet.fill;
    final note = inWhatsApp
        ? l.addedNote
        : missing > 0
        ? l.needMore(missing, PackRules.minStickers)
        : null;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.m),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  note,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: ink.withValues(alpha: 0.8)),
                ),
              ),
            ),
          AnimatedSwitcher(
            duration: reduceMotion ? Duration.zero : Motion.small,
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: Tween(begin: 0.9, end: 1.0).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
              ),
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: inWhatsApp
                ? _AddedPill(key: const ValueKey('added'), ink: ink)
                : FilledButton(
                    key: const ValueKey('add'),
                    style: FilledButton.styleFrom(
                      backgroundColor: ink,
                      foregroundColor: label,
                      disabledBackgroundColor: ink.withValues(alpha: 0.14),
                      disabledForegroundColor: ink.withValues(alpha: 0.55),
                    ),
                    onPressed: missing == 0 ? onAdd : null,
                    child: busy
                        ? Semantics(
                            label: l.addingToWhatsApp,
                            child: SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: label,
                              ),
                            ),
                          )
                        : Text(l.addToWhatsApp),
                  ),
          ),
        ],
      ),
    );
  }
}

/// The finished state: an outlined pill with a check that pops in.
class _AddedPill extends StatelessWidget {
  const _AddedPill({super.key, required this.ink});

  final Color ink;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: L10n.of(context).addedToWhatsApp,
      excludeSemantics: true,
      child: Container(
        height: 58,
        decoration: ShapeDecoration(
          shape: StadiumBorder(side: BorderSide(color: ink, width: 2)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
              duration: Motion.slap,
              curve: Curves.elasticOut,
              builder: (context, t, child) =>
                  Transform.scale(scale: t, child: child),
              child: DecoratedBox(
                decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Icon(
                    LucideIcons.check,
                    size: 16,
                    color: ink.computeLuminance() > 0.5
                        ? const Color(0xFF14163A)
                        : Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: Space.s),
            Text(
              L10n.of(context).addedToWhatsApp,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renaming happens on a slip of the pack's own sheet, in the same big type
/// the name is shown in.
class _RenameSheet extends StatefulWidget {
  const _RenameSheet({required this.initial, required this.sheet});

  final String initial;
  final SheetColor sheet;

  @override
  State<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<_RenameSheet> {
  late final _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final ink = widget.sheet.ink;
    final fill = widget.sheet.fill;
    final label = ink.computeLuminance() > 0.5 ? const Color(0xFF14163A) : fill;
    final canSave = _controller.text.trim().isNotEmpty;
    void submit() {
      if (canSave) Navigator.pop(context, _controller.text.trim());
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Theme(
        data: Theme.of(context).copyWith(
          textSelectionTheme: TextSelectionThemeData(
            cursorColor: ink,
            selectionColor: ink.withValues(alpha: 0.22),
            selectionHandleColor: ink,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.l,
                Space.l,
                Space.l,
                Space.l,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l.packNameTitle,
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: ink.withValues(alpha: 0.7)),
                  ),
                  TextField(
                    controller: _controller,
                    autofocus: true,
                    cursorWidth: 3,
                    cursorRadius: const Radius.circular(2),
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(PackRules.maxNameLength),
                    ],
                    style: Display.title(ink, _controller.text),
                    decoration: InputDecoration(
                      filled: false,
                      hintText: l.packNameHint,
                      hintStyle: Display.title(
                        ink.withValues(alpha: 0.3),
                        l.packNameHint,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: Space.m,
                      ),
                      border: UnderlineInputBorder(
                        borderSide: BorderSide(
                          color: ink.withValues(alpha: 0.25),
                          width: 2,
                        ),
                      ),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(
                          color: ink.withValues(alpha: 0.25),
                          width: 2,
                        ),
                      ),
                      focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: ink, width: 2),
                      ),
                    ),
                    onSubmitted: (_) => submit(),
                  ),
                  const SizedBox(height: Space.xl),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: ink,
                            minimumSize: const Size.fromHeight(58),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: Text(l.cancel),
                        ),
                      ),
                      const SizedBox(width: Space.m),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: ink,
                            foregroundColor: label,
                            disabledBackgroundColor: ink.withValues(
                              alpha: 0.14,
                            ),
                            disabledForegroundColor: ink.withValues(
                              alpha: 0.55,
                            ),
                          ),
                          onPressed: canSave ? submit : null,
                          child: Text(l.save),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
