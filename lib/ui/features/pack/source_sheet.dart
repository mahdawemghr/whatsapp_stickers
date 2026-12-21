import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../domain/models/sticker_pack.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/theme.dart';

/// What the next sticker is made from: an existing file chosen with any app
/// on the phone, or a new one from the camera.
typedef StickerSource = ({bool video, bool camera});

/// Asks what the next sticker is made from. Only offers the kind that fits
/// the pack, because WhatsApp refuses packs that mix still and animated
/// stickers.
Future<StickerSource?> showSourceSheet(
  BuildContext context, {
  StickerKind? packKind,
}) {
  return showModalBottomSheet<StickerSource>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      final palette = Palette.of(context);
      final l = L10n.of(context);
      final note = switch (packKind) {
        StickerKind.still => l.sourceNoteStill,
        StickerKind.animated => l.sourceNoteAnimated,
        null => l.sourceNoteAny,
      };
      final colors = SheetColor.all;
      void pick(bool video, bool camera) =>
          Navigator.of(context).pop((video: video, camera: camera));

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Space.l,
            Space.m,
            Space.l,
            Space.l,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.addStickerTitle, style: text.titleLarge),
              const SizedBox(height: Space.xs),
              Text(
                note,
                style: text.bodyMedium?.copyWith(color: palette.slate),
              ),
              const SizedBox(height: Space.m),
              if (packKind != StickerKind.animated)
                _SourceRow(
                  icon: LucideIcons.image,
                  title: l.sourcePhoto,
                  detail: l.sourcePhotoDetail,
                  cameraIcon: LucideIcons.camera,
                  cameraLabel: l.takePhoto,
                  color: colors[0],
                  onChoose: () => pick(false, false),
                  onCamera: () => pick(false, true),
                ),
              if (packKind == null) const SizedBox(height: Space.s),
              if (packKind != StickerKind.still)
                _SourceRow(
                  icon: LucideIcons.film,
                  title: l.sourceVideo,
                  detail: l.sourceVideoDetail,
                  cameraIcon: LucideIcons.video,
                  cameraLabel: l.recordVideo,
                  color: colors[1],
                  onChoose: () => pick(true, false),
                  onCamera: () => pick(true, true),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// One kind of source: the wide part chooses an existing file, the end
/// part opens the camera.
class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.cameraIcon,
    required this.cameraLabel,
    required this.color,
    required this.onChoose,
    required this.onCamera,
  });

  final IconData icon;
  final String title;
  final String detail;
  final IconData cameraIcon;
  final String cameraLabel;
  final SheetColor color;
  final VoidCallback onChoose;
  final VoidCallback onCamera;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = Palette.of(context);
    return Material(
      color: color.fill,
      borderRadius: Radii.sheet,
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: '$title. $detail',
                excludeSemantics: true,
                child: InkWell(
                  onTap: onChoose,
                  child: Padding(
                    padding: const EdgeInsets.all(Space.m),
                    child: Row(
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: palette.surface,
                            shape: BoxShape.circle,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Icon(icon, color: color.ink, size: 24),
                          ),
                        ),
                        const SizedBox(width: Space.m),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                style: text.titleMedium?.copyWith(
                                  color: color.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                detail,
                                style: text.bodySmall?.copyWith(
                                  color: color.ink.withValues(alpha: 0.75),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              indent: Space.m,
              endIndent: Space.m,
              color: color.ink.withValues(alpha: 0.18),
            ),
            Semantics(
              button: true,
              label: cameraLabel,
              excludeSemantics: true,
              child: InkWell(
                onTap: onCamera,
                child: SizedBox(
                  width: 84,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(cameraIcon, color: color.ink, size: 24),
                      const SizedBox(height: 4),
                      Text(
                        cameraLabel,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: text.labelSmall?.copyWith(color: color.ink),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
