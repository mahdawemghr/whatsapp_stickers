import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../domain/models/failure.dart';
import '../../../domain/models/sticker_edit.dart';
import '../../../domain/models/sticker_pack.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/theme.dart';
import 'pack_view_model.dart';

enum _TooBigChoice { editAgain, smaller }

/// Makes [edited] into a sticker. When it comes out over WhatsApp's size
/// limit, asks whether to edit it again, make it smaller or give up, and
/// keeps going until it fits or the user stops.
///
/// [editAgain] reopens the editor on what was last made and returns the new
/// edit, or null if the user backed out.
Future<({bool made, Failure? failure})> makeStickerFlow(
  BuildContext context,
  PackViewModel viewModel,
  EditedSticker edited, {
  Sticker? replacing,
  required Future<EditedSticker?> Function(EditedSticker previous) editAgain,
}) async {
  var current = edited;
  var smaller = false;
  while (true) {
    final failure = await viewModel.addEdited(
      current,
      replacing: replacing,
      smaller: smaller,
    );
    if (failure == null) return (made: true, failure: null);
    final tooBig =
        failure.problem == Problem.photoTooDetailed ||
        failure.problem == Problem.clipTooBusy;
    if (!tooBig) return (made: false, failure: failure);
    if (!context.mounted) return (made: false, failure: null);
    final choice = await _askTooBig(
      context,
      video: current is EditedClip,
      triedSmaller: smaller,
    );
    switch (choice) {
      case _TooBigChoice.smaller:
        smaller = true;
      case _TooBigChoice.editAgain:
        final again = await editAgain(current);
        if (again == null) return (made: false, failure: null);
        current = again;
        smaller = false;
      case null:
        return (made: false, failure: null);
    }
  }
}

Future<_TooBigChoice?> _askTooBig(
  BuildContext context, {
  required bool video,
  required bool triedSmaller,
}) {
  return showDialog<_TooBigChoice>(
    context: context,
    builder: (context) {
      final l = L10n.of(context);
      final text = Theme.of(context).textTheme;
      final palette = Palette.of(context);
      return AlertDialog(
        icon: const Icon(LucideIcons.fileWarning),
        title: Text(l.tooBigTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(video ? l.tooBigVideo : l.tooBigPhoto, style: text.bodyLarge),
            const SizedBox(height: Space.s),
            Text(
              triedSmaller
                  ? (video ? l.tooBigStillVideo : l.tooBigStillPhoto)
                  : (video ? l.tooBigHowVideo : l.tooBigHowPhoto),
              style: text.bodyMedium?.copyWith(color: palette.slate),
            ),
          ],
        ),
        actionsOverflowButtonSpacing: Space.xs,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.cancel),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, _TooBigChoice.editAgain),
            child: Text(l.editAgain),
          ),
          if (!triedSmaller)
            FilledButton(
              onPressed: () => Navigator.pop(context, _TooBigChoice.smaller),
              child: Text(l.makeSmaller),
            ),
        ],
      );
    },
  );
}
