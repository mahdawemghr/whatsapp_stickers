import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../domain/models/sticker_edit.dart';
import '../../../domain/models/sticker_pack.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/emoji_picker.dart';
import '../../core/failure_text.dart';
import '../../core/sticker_tile.dart';
import '../../core/theme.dart';
import '../editor/editor_screen.dart';
import 'make_sticker_flow.dart';
import 'pack_view_model.dart';
import 'sound_widgets.dart';

String stickerHeroTag(Sticker sticker) => 'sticker-${sticker.id}';

/// One sticker, big, with what can be done to it. Swipe for the others.
class StickerViewScreen extends StatefulWidget {
  const StickerViewScreen({
    super.key,
    required this.viewModel,
    required this.initialIndex,
  });

  final PackViewModel viewModel;
  final int initialIndex;

  @override
  State<StickerViewScreen> createState() => _StickerViewScreenState();
}

class _StickerViewScreenState extends State<StickerViewScreen> {
  late int _index = widget.initialIndex;
  late final _pages = PageController(initialPage: widget.initialIndex);

  PackViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.addListener(_packChanged);
  }

  @override
  void dispose() {
    _vm.removeListener(_packChanged);
    _pages.dispose();
    super.dispose();
  }

  void _packChanged() {
    final stickers = _vm.pack?.stickers ?? const [];
    if (stickers.isEmpty) {
      // The last sticker (or the whole pack) is gone: nothing left to show.
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
      return;
    }
    if (_index >= stickers.length) _index = stickers.length - 1;
    if (mounted) setState(() {});
  }

  void _show(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit(Sticker sticker, SheetColor sheet, bool animated) async {
    final l = L10n.of(context);
    // Stickers made with this version reopen with their source and settings.
    final recipe = await _vm.recipeFor(sticker);
    if (!mounted) return;
    if (recipe == null && animated) {
      // Video stickers made before recipes were kept have no video left.
      _show(l.cantEditOldVideo);
      return;
    }
    Future<EditedSticker?> openEditor({
      EditedSticker? previous,
    }) => Navigator.of(context).push<EditedSticker>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => StickerEditorScreen(
          path:
              previous?.recipe?.source ??
              recipe?.source ??
              _vm.stickerFile(sticker).path,
          isVideo: animated,
          encoder: _vm.encoder,
          remover: _vm.remover,
          sheet: sheet,
          initialEmojis: previous?.emojis ?? sticker.emojis,
          // An old sticker already has its border; a second would double it.
          initialBorder: false,
          recipe: previous?.recipe ?? recipe,
        ),
      ),
    );
    final edited = await openEditor();
    if (edited == null || !mounted) return;
    final result = await makeStickerFlow(
      context,
      _vm,
      edited,
      replacing: sticker,
      editAgain: (previous) => openEditor(previous: previous),
    );
    if (!mounted) return;
    if (result.failure case final failure?) {
      _show(failure.text(l));
    } else if (result.made) {
      HapticFeedback.lightImpact();
      _show(l.stickerUpdated);
    }
  }

  Future<void> _emojis(Sticker sticker, SheetColor sheet) async {
    final l = L10n.of(context);
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        var picked = sticker.emojis;
        return StatefulBuilder(
          builder: (context, setSheet) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.l,
                Space.l,
                Space.l,
                Space.l,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.emojiTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: Space.xs),
                  Text(
                    l.emojiNote,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: Palette.of(context).slate),
                  ),
                  const SizedBox(height: Space.m),
                  EmojiPicker(
                    picked: picked,
                    highlight: sheet.fill,
                    onChanged: (next) {
                      setSheet(() => picked = next);
                      _vm.setEmojis(sticker, next);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _delete(Sticker sticker) async {
    final l = L10n.of(context);
    final error = Theme.of(context).colorScheme.error;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.deleteStickerTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: error),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await _vm.deleteSticker(sticker);
  }

  @override
  Widget build(BuildContext context) {
    final pack = _vm.pack;
    if (pack == null || pack.stickers.isEmpty) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final l = L10n.of(context);
    final sheet = SheetColor.forPack(pack);
    final ink = sheet.ink;
    final stickers = pack.stickers;
    final index = _index.clamp(0, stickers.length - 1);
    final current = stickers[index];
    final busy = _vm.task == PackTask.makingSticker;
    final animated = pack.kind == StickerKind.animated;

    return Scaffold(
      backgroundColor: sheet.fill,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(LucideIcons.x),
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: () => Navigator.of(context).pop(),
        ),
        centerTitle: true,
        title: Text(
          l.stickerPosition(index + 1, stickers.length),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: stickers.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) => _StickerPage(
                viewModel: _vm,
                sticker: stickers[i],
                isIcon: i == 0,
                ink: ink,
                busy: busy && i == index,
              ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
            child: ContentWidth(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: Radii.sheet,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s),
                  child: Row(
                    children: [
                      _Action(
                        icon: LucideIcons.pencil,
                        label: l.editSticker,
                        onTap: busy
                            ? null
                            : () => _edit(current, sheet, animated),
                      ),
                      _Action(
                        icon: LucideIcons.smilePlus,
                        label: l.emojiTitle,
                        onTap: busy ? null : () => _emojis(current, sheet),
                      ),
                      _Action(
                        icon: LucideIcons.star,
                        label: l.makeIcon,
                        tooltip: l.packIconNote,
                        onTap: busy || index == 0
                            ? null
                            : () async {
                                await _vm.useAsIcon(current);
                                if (!mounted) return;
                                HapticFeedback.selectionClick();
                                setState(() => _index = 0);
                                _pages.jumpToPage(0);
                              },
                      ),
                      _Action(
                        icon: LucideIcons.trash2,
                        label: l.delete,
                        color: Theme.of(context).colorScheme.error,
                        onTap: busy ? null : () => _delete(current),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StickerPage extends StatelessWidget {
  const _StickerPage({
    required this.viewModel,
    required this.sticker,
    required this.isIcon,
    required this.ink,
    required this.busy,
  });

  final PackViewModel viewModel;
  final Sticker sticker;
  final bool isIcon;
  final Color ink;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(
          math.min(constraints.maxWidth - Space.xxl * 2, 340.0),
          constraints.maxHeight - 120,
        );
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: math.max(side, 120),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: stickerHeroTag(sticker),
                      child: DieCutSticker(
                        file: viewModel.stickerFile(sticker),
                        semanticLabel: sticker.emojis.join(' '),
                      ),
                    ),
                    if (viewModel.soundFile(sticker) case final sound?
                        when !busy)
                      PositionedDirectional(
                        top: 0,
                        end: 0,
                        child: PlaySoundButton(
                          key: ValueKey(sound.path),
                          file: sound,
                        ),
                      ),
                    if (busy)
                      Center(
                        child: Semantics(
                          label: l.makingSticker,
                          child: CircularProgressIndicator(color: ink),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Space.l),
              Text(
                sticker.emojis.join('  '),
                style: const TextStyle(fontSize: 26),
              ),
              const SizedBox(height: Space.s),
              AnimatedOpacity(
                opacity: isIcon ? 1 : 0,
                duration: Motion.small,
                child: Semantics(
                  label: l.isPackIcon,
                  excludeSemantics: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.star, size: 16, color: ink),
                      const SizedBox(width: Space.xs),
                      Text(
                        l.packIconBadge,
                        style: text.labelLarge?.copyWith(color: ink),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final base = color ?? Palette.of(context).ink;
    final tint = onTap == null ? base.withValues(alpha: 0.35) : base;
    final button = InkWell(
      onTap: onTap,
      borderRadius: Radii.control,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: tint, size: 22),
            const SizedBox(height: Space.xs),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: tint),
            ),
          ],
        ),
      ),
    );
    return Expanded(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        child: tooltip == null
            ? button
            : Tooltip(message: tooltip, child: button),
      ),
    );
  }
}
