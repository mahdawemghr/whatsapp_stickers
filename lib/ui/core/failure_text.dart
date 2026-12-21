import '../../domain/models/failure.dart';
import '../../domain/models/sticker_pack.dart';
import '../../l10n/app_localizations.dart';

extension FailureText on Failure {
  String text(L10n l) => switch (problem) {
    Problem.packFull => l.problemPackFull(PackRules.maxStickers),
    Problem.mixedKinds => l.problemMixedKinds,
    Problem.photoTooDetailed => l.problemPhotoTooDetailed,
    Problem.clipTooBusy => l.problemClipTooBusy,
    Problem.unreadable => l.problemUnreadable,
    Problem.noSpace => l.problemNoSpace,
    Problem.stickerFailed => l.problemStickerFailed,
    Problem.deleteFailed => l.problemDeleteFailed,
    Problem.whatsAppMissing => l.problemWhatsAppMissing,
    Problem.whatsAppOld => l.problemWhatsAppOld,
    Problem.whatsAppRejected => l.problemWhatsAppRejected(detail ?? ''),
    Problem.whatsAppAndroidOnly => l.problemWhatsAppAndroidOnly,
    Problem.whatsAppFailed => l.problemWhatsAppFailed,
  };
}
