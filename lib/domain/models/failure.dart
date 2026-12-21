/// Something the user needs to hear about. Screens word it in their language.
enum Problem {
  packFull,
  mixedKinds,
  photoTooDetailed,
  clipTooBusy,
  unreadable,
  noSpace,
  stickerFailed,
  deleteFailed,
  whatsAppMissing,
  whatsAppOld,
  whatsAppRejected,
  whatsAppAndroidOnly,
  whatsAppFailed,
}

class Failure {
  const Failure(this.problem, [this.detail]);

  final Problem problem;

  /// Extra words from outside the app, such as WhatsApp's own reason.
  final String? detail;
}
