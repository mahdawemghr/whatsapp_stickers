import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../dependencies.dart';
import '../../../domain/models/sticker_pack.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/sticker_tile.dart';
import '../../core/theme.dart';
import '../pack/pack_screen.dart';
import 'packs_view_model.dart';

/// Sheets lean alternately, like a stack of real sticker sheets.
double _sheetTilt(int index) => (index.isEven ? -2.2 : 1.6) * math.pi / 180;

class PacksScreen extends StatefulWidget {
  const PacksScreen({super.key, required this.dependencies});

  final Dependencies dependencies;

  @override
  State<PacksScreen> createState() => _PacksScreenState();
}

class _PacksScreenState extends State<PacksScreen>
    with SingleTickerProviderStateMixin {
  late final _viewModel = PacksViewModel(
    repository: widget.dependencies.repository,
    whatsAppStatus: widget.dependencies.whatsAppStatus,
  );

  /// The sheets deal in one after another, once, when the app opens.
  late final _entrance = AnimationController(
    vsync: this,
    duration: Motion.entrance,
  );

  // Coming back from WhatsApp (or anywhere) is when a pack may have been
  // added or removed there.
  late final AppLifecycleListener _lifecycle;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _viewModel.refreshWhatsApp);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entrance.isDismissed) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _entrance.value = 1;
      } else {
        _entrance.forward();
      }
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _entrance.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _newPack() async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final pack = await _viewModel.createPack(
        L10n.of(context).defaultPackName,
      );
      if (mounted) _open(pack);
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _open(StickerPack pack) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PackScreen(dependencies: widget.dependencies, packId: pack.id),
      ),
    );
    _viewModel.refreshWhatsApp();
  }

  void _switchLanguage() {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    widget.dependencies.settings.setLanguage(arabic ? 'en' : 'ar');
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final l = L10n.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          child: ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) {
              final packs = _viewModel.packs;
              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      Space.l,
                      Space.m,
                      Space.s,
                      Space.xl,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: Space.xl),
                              child: Semantics(
                                header: true,
                                child: Text(
                                  l.homeTitle,
                                  style: Display.hero(palette.ink, l.homeTitle),
                                ),
                              ),
                            ),
                          ),
                          _LanguageButton(onPressed: _switchLanguage),
                        ],
                      ),
                    ),
                  ),
                  if (packs.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyState(onCreate: _creating ? null : _newPack),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        Space.l,
                        0,
                        Space.l,
                        120,
                      ),
                      sliver: SliverList.separated(
                        itemCount: packs.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: Space.l),
                        itemBuilder: (context, i) => _DealIn(
                          key: ValueKey(packs[i].id),
                          animation: _entrance,
                          index: i,
                          child: _PackSheet(
                            pack: packs[i],
                            angle: _sheetTilt(i),
                            inWhatsApp: _viewModel.isInWhatsApp(packs[i]),
                            dependencies: widget.dependencies,
                            onTap: () => _open(packs[i]),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => _viewModel.packs.isEmpty
            ? const SizedBox.shrink()
            : FilledButton.icon(
                onPressed: _creating ? null : _newPack,
                icon: const Icon(LucideIcons.plus),
                label: Text(l.newPack),
              ),
      ),
    );
  }
}

/// Names the other language in its own script, so the person who needs it
/// can read it.
class _LanguageButton extends StatelessWidget {
  const _LanguageButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final palette = Palette.of(context);
    return Tooltip(
      message: l.switchLanguageTooltip,
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: palette.ink,
          minimumSize: const Size(minTapTarget, minTapTarget),
        ),
        icon: const Icon(LucideIcons.languages, size: 18),
        label: Text(
          l.switchLanguage,
          style: TextStyle(
            fontFamily: hasArabic(l.switchLanguage)
                ? Fonts.arabicText
                : Fonts.text,
            fontVariations: weight(700),
          ),
        ),
      ),
    );
  }
}

/// Drops a sheet into place with a small turn, a beat after the one above.
class _DealIn extends StatelessWidget {
  const _DealIn({
    super.key,
    required this.animation,
    required this.index,
    required this.child,
  });

  final Animation<double> animation;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Past the first screenful nobody sees the deal, so later ones share a slot.
    final start = math.min(index, 5) * 0.09;
    final settle = CurvedAnimation(
      parent: animation,
      curve: Interval(start, start + 0.55, curve: Curves.easeOutBack),
    );
    final fade = CurvedAnimation(
      parent: animation,
      curve: Interval(start, start + 0.25, curve: Curves.easeOut),
    );
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = settle.value;
        return Opacity(
          opacity: fade.value,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 48),
            child: Transform.rotate(angle: (1 - t) * 0.06, child: child),
          ),
        );
      },
    );
  }
}

/// One pack, drawn as a tilted sticker sheet in the pack's own colour.
class _PackSheet extends StatelessWidget {
  const _PackSheet({
    required this.pack,
    required this.angle,
    required this.inWhatsApp,
    required this.dependencies,
    required this.onTap,
  });

  final StickerPack pack;
  final double angle;
  final bool inWhatsApp;
  final Dependencies dependencies;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final sheet = SheetColor.forPack(pack);
    final count = pack.stickers.length;
    final details = pack.kind == StickerKind.animated
        ? l.animatedStickerCount(count)
        : l.stickerCount(count);
    final shown = pack.stickers.take(4).toList();
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Semantics(
      button: true,
      label: [pack.name, details, if (inWhatsApp) l.addedBadge].join(', '),
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned.fill(
              child: SheetBackdrop(
                packId: pack.id,
                color: sheet.fill,
                angle: angle,
                shadow: true,
              ),
            ),
            Transform.rotate(
              angle: angle,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.l,
                  Space.l,
                  Space.l,
                  Space.l + 2,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        for (var i = 0; i < 4; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(
                                end: Space.xs,
                              ),
                              child: i < shown.length
                                  ? DieCutSticker(
                                      file: dependencies.repository
                                          .thumbnailFile(pack.id, shown[i]),
                                      angle: tiltFor(shown[i].id),
                                    )
                                  : i < 3 && shown.isEmpty
                                  ? DashedSlot(
                                      color: sheet.ink.withValues(alpha: 0.35),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: Space.m),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pack.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Display.packName(sheet.ink, pack.name),
                              ),
                              const SizedBox(height: Space.xs),
                              Wrap(
                                spacing: Space.s,
                                runSpacing: Space.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    details,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: sheet.ink.withValues(
                                            alpha: 0.75,
                                          ),
                                        ),
                                  ),
                                  if (inWhatsApp) InWhatsAppBadge(sheet: sheet),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: Space.m),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: sheet.ink,
                            shape: BoxShape.circle,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Transform.flip(
                              flipX: rtl,
                              child: Icon(
                                LucideIcons.arrowUpRight,
                                size: 20,
                                color: sheet.fill,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCreate});

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final palette = Palette.of(context);
    final sheet = SheetColor.all.first;
    final angle = _sheetTilt(0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Transform.rotate(
            angle: angle,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: sheet.fill,
                borderRadius: Radii.sheet,
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x2214163A),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(Space.l),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        for (var i = 0; i < 3; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(
                                end: Space.s,
                              ),
                              child: DashedSlot(
                                color: sheet.ink.withValues(alpha: 0.35),
                                child: i == 0
                                    ? Icon(
                                        LucideIcons.plus,
                                        color: sheet.ink.withValues(alpha: 0.6),
                                      )
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: Space.xl),
                    Text(
                      l.emptyTitle,
                      style: Display.title(sheet.ink, l.emptyTitle),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.xl),
          Text(
            l.emptyBody,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: palette.slate),
          ),
          const Spacer(),
          const SizedBox(height: Space.l),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: onCreate, child: Text(l.newPack)),
          ),
        ],
      ),
    );
  }
}
