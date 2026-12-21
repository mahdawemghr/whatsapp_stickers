import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../domain/models/sticker_pack.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/theme.dart';

enum StickerSource { photo, camera, video }

/// Asks where the next sticker comes from. Only offers sources that fit the
/// pack, because WhatsApp refuses packs that mix still and animated stickers.
Future<StickerSource?> showSourceSheet(
  BuildContext context, {
  StickerKind? packKind,
}) {
  return showModalBottomSheet<StickerSource>(
    context: context,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      final palette = Palette.of(context);
      final l = L10n.of(context);
      final note = switch (packKind) {
        StickerKind.still => l.sourceNoteStill,
        StickerKind.animated => l.sourceNoteAnimated,
        null => l.sourceNoteAny,
      };

      Widget option(
        StickerSource source,
        IconData icon,
        String label,
        String detail,
        SheetColor color,
      ) => ListTile(
        leading: DecoratedBox(
          decoration: BoxDecoration(color: color.fill, shape: BoxShape.circle),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(icon, color: color.ink, size: 22),
          ),
        ),
        title: Text(label, style: text.titleMedium),
        subtitle: Text(detail, style: text.bodySmall),
        minTileHeight: 72,
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.l),
        onTap: () => Navigator.of(context).pop(source),
      );
      final colors = SheetColor.all;

      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.l,
                  0,
                  Space.l,
                  Space.xs,
                ),
                child: Text(l.addStickerTitle, style: text.titleLarge),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.l,
                  0,
                  Space.l,
                  Space.m,
                ),
                child: Text(
                  note,
                  style: text.bodyMedium?.copyWith(color: palette.slate),
                ),
              ),
              if (packKind != StickerKind.animated) ...[
                option(
                  StickerSource.photo,
                  LucideIcons.image,
                  l.sourcePhoto,
                  l.sourcePhotoDetail,
                  colors[0],
                ),
                option(
                  StickerSource.camera,
                  LucideIcons.camera,
                  l.sourceCamera,
                  l.sourceCameraDetail,
                  colors[3],
                ),
              ],
              if (packKind != StickerKind.still)
                option(
                  StickerSource.video,
                  LucideIcons.film,
                  l.sourceVideo,
                  l.sourceVideoDetail,
                  colors[1],
                ),
              const SizedBox(height: Space.m),
            ],
          ),
        ),
      );
    },
  );
}
