// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class L10nAr extends L10n {
  L10nAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'بيلي';

  @override
  String get homeTitle => 'ملصقاتك';

  @override
  String get newPack => 'حزمة جديدة';

  @override
  String get defaultPackName => 'ملصقاتي';

  @override
  String get emptyTitle => 'اصنع أول حزمة';

  @override
  String get emptyBody =>
      'حوّل صورك وفيديوهاتك القصيرة إلى ملصقات، ثم أضفها إلى واتساب.';

  @override
  String get switchLanguage => 'English';

  @override
  String get switchLanguageTooltip => 'التبديل إلى الإنجليزية';

  @override
  String stickerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ملصق',
      many: '$count ملصقًا',
      few: '$count ملصقات',
      two: 'ملصقان',
      one: 'ملصق واحد',
      zero: 'لا ملصقات بعد',
    );
    return '$_temp0';
  }

  @override
  String animatedStickerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'متحركة، $count ملصق',
      many: 'متحركة، $count ملصقًا',
      few: 'متحركة، $count ملصقات',
      two: 'متحركة، ملصقان',
      one: 'متحركة، ملصق واحد',
    );
    return '$_temp0';
  }

  @override
  String packFill(int count, int max) {
    return '$count من $max';
  }

  @override
  String packFillAnimated(int count, int max) {
    return '$count من $max، متحركة';
  }

  @override
  String get addedBadge => 'في واتساب';

  @override
  String get renamePack => 'إعادة تسمية الحزمة';

  @override
  String get deletePack => 'حذف الحزمة';

  @override
  String get deletePackTitle => 'حذف هذه الحزمة؟';

  @override
  String get deletePackBody =>
      'ستُحذف ملصقاتها من هذا الهاتف. الملصقات المضافة إلى واتساب تبقى هناك.';

  @override
  String get keep => 'إبقاء';

  @override
  String get delete => 'حذف';

  @override
  String get cancel => 'إلغاء';

  @override
  String get save => 'حفظ';

  @override
  String get packNameTitle => 'اسم الحزمة';

  @override
  String get packNameHint => 'مزاج الدوام';

  @override
  String get packGone => 'تم حذف هذه الحزمة.';

  @override
  String stickerSemantics(int index, int count) {
    return 'الملصق $index من $count، فتح';
  }

  @override
  String get useAsIcon => 'اجعله أيقونة الحزمة';

  @override
  String get isPackIcon => 'هذه أيقونة الحزمة';

  @override
  String get packIconNote => 'يعرض واتساب أول ملصق كأيقونة للحزمة.';

  @override
  String get addSticker => 'إضافة ملصق';

  @override
  String get makingSticker => 'جارٍ صنع الملصق';

  @override
  String needMore(int count, int min) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'أضف $count ملصقات بعد. يحتاج واتساب $min على الأقل.',
      two: 'أضف ملصقين بعد. يحتاج واتساب $min على الأقل.',
      one: 'أضف ملصقًا واحدًا بعد. يحتاج واتساب $min على الأقل.',
    );
    return '$_temp0';
  }

  @override
  String get addToWhatsApp => 'أضف إلى واتساب';

  @override
  String get addingToWhatsApp => 'جارٍ الإضافة إلى واتساب';

  @override
  String get addedToWhatsApp => 'مضافة إلى واتساب';

  @override
  String get addedNote =>
      'موجودة في واتساب. الملصقات الجديدة تظهر هناك تلقائيًا.';

  @override
  String get addedToast => 'تمت الإضافة. افتح أي محادثة في واتساب واستخدمها.';

  @override
  String get addStickerTitle => 'إضافة ملصق';

  @override
  String get sourceNoteAny =>
      'الحزمة تحتوي إما ملصقات ثابتة أو متحركة، وليس الاثنين معًا.';

  @override
  String get sourceNoteStill =>
      'هذه الحزمة فيها ملصقات ثابتة، لذا ضع الفيديوهات في حزمة جديدة.';

  @override
  String get sourceNoteAnimated =>
      'هذه الحزمة متحركة، لذا ضع الصور في حزمة جديدة.';

  @override
  String get sourcePhoto => 'صورة';

  @override
  String get sourcePhotoDetail =>
      'يصنع ملصقًا ثابتًا. اختر من المعرض أو الملفات أو أي تطبيق.';

  @override
  String get sourceVideo => 'فيديو';

  @override
  String get sourceVideoDetail =>
      'يصنع ملصقًا متحركًا حتى 6 ثوانٍ. اختر من المعرض أو الملفات أو أي تطبيق.';

  @override
  String get cantOpenGallery =>
      'لا يوجد تطبيق على هذا الهاتف يفتح الصور أو الفيديوهات.';

  @override
  String get cantOpenCamera =>
      'تعذّر فتح الكاميرا. تحقق من أذونات التطبيق في الإعدادات.';

  @override
  String problemPackFull(int max) {
    return 'الحزمة ممتلئة. يسمح واتساب بـ $max ملصقًا في كل حزمة.';
  }

  @override
  String get problemMixedKinds =>
      'لا يمكن جمع ملصقات ثابتة ومتحركة في حزمة واحدة. ابدأ حزمة جديدة لهذا الملصق.';

  @override
  String get problemPhotoTooDetailed =>
      'هذه الصورة مليئة بالتفاصيل ولا تتسع في حد واتساب البالغ 100 كيلوبايت.';

  @override
  String get problemClipTooBusy =>
      'هذا المقطع مزدحم ولا يتسع في حد واتساب البالغ 500 كيلوبايت. جرّب جزءًا أقصر أو أهدأ.';

  @override
  String get problemUnreadable => 'تعذّرت قراءة هذا الملف. جرّب ملفًا آخر.';

  @override
  String get problemNoSpace =>
      'تعذّر حفظ الملصق. تأكد من وجود مساحة فارغة في هاتفك.';

  @override
  String get problemStickerFailed =>
      'تعذّر صنع هذا الملصق. حاول مجددًا أو اختر ملفًا آخر.';

  @override
  String get problemDeleteFailed => 'تعذّر حذف هذه الحزمة. حاول مجددًا.';

  @override
  String get problemWhatsAppMissing => 'واتساب غير مثبّت على هذا الهاتف.';

  @override
  String get problemWhatsAppOld =>
      'هذا الإصدار من واتساب لا يدعم إضافة الحزم. حدّث واتساب وحاول مجددًا.';

  @override
  String problemWhatsAppRejected(String detail) {
    return 'لم يقبل واتساب هذه الحزمة: $detail';
  }

  @override
  String get problemWhatsAppAndroidOnly =>
      'الإضافة إلى واتساب متاحة على أندرويد حاليًا.';

  @override
  String get problemWhatsAppFailed => 'تعذّر فتح واتساب. حاول مجددًا.';

  @override
  String get editTitle => 'تعديل الملصق';

  @override
  String get editHint =>
      'اسحب الصورة أو العبارة لتحريكها. قرّب بإصبعين لتغيير الحجم، ولُفّ العبارة لتدويرها. انقر مرتين لإعادة الصورة.';

  @override
  String get captionHint => 'أضف عبارة';

  @override
  String get captionColor => 'لون العبارة';

  @override
  String get whiteBorder => 'إطار أبيض';

  @override
  String get trimTitle => 'جزء الفيديو';

  @override
  String clipSeconds(String seconds) {
    return '$seconds ثانية';
  }

  @override
  String clipSpeed(String speed) {
    return 'يُعرض أسرع $speed× ليتسع في 6 ثوانٍ';
  }

  @override
  String get makeSticker => 'اصنع الملصق';

  @override
  String get chatPreview => 'معاينة في المحادثة';

  @override
  String get chatSample => 'شوف شسويت 👇';

  @override
  String get removeBackground => 'إزالة الخلفية';

  @override
  String get removeBackgroundNote => 'يبقي العنصر الرئيسي فقط، وتتم على هاتفك.';

  @override
  String get removingBackground => 'جارٍ إزالة الخلفية';

  @override
  String get cutoutNotReady =>
      'أداة إزالة الخلفية ما زالت تُحمَّل. حاول بعد دقيقة.';

  @override
  String get cutoutNoSubject => 'لم نجد عنصرًا واضحًا في هذه الصورة.';

  @override
  String get cutoutUnsupported => 'إزالة الخلفية متاحة على أندرويد حاليًا.';

  @override
  String get touchUp => 'تنقيح الحواف';

  @override
  String get brushErase => 'مسح';

  @override
  String get brushRestore => 'استرجاع';

  @override
  String get brushSize => 'حجم الفرشاة';

  @override
  String get brushHint => 'ارسم لمسح أجزاء من الصورة أو لاسترجاعها.';

  @override
  String get undo => 'تراجع';

  @override
  String get done => 'تم';

  @override
  String get emojiTitle => 'الإيموجي';

  @override
  String get emojiNote =>
      'يقترح واتساب هذا الملصق عندما يكتب أحدهم هذه الرموز. اختر حتى 3.';

  @override
  String stickerPosition(int index, int count) {
    return '$index من $count';
  }

  @override
  String get editSticker => 'تعديل';

  @override
  String get makeIcon => 'اجعله أيقونة';

  @override
  String get packIconBadge => 'أيقونة الحزمة';

  @override
  String get deleteStickerTitle => 'حذف هذا الملصق؟';

  @override
  String get stickerUpdated => 'تم تحديث الملصق';

  @override
  String get cantOpenFiles => 'تعذّرت قراءة هذا الملف. جرّب ملفًا آخر.';

  @override
  String get notAPicture => 'هذا الملف ليس صورة.';

  @override
  String get toolTrim => 'قصّ';

  @override
  String get toolCrop => 'إطار';

  @override
  String get toolText => 'نص';

  @override
  String get toolBackground => 'الخلفية';

  @override
  String get trimHint =>
      'اسحب الطرفين لاختيار اللحظة. انقر على الفيديو للتشغيل أو الإيقاف.';

  @override
  String get cropHint =>
      'اسحب للتحريك، وقرّب بإصبعين للتكبير. انقر مرتين للملاءمة.';

  @override
  String get textEmptyHint => 'اكتب نصاً لإضافته إلى الملصق.';

  @override
  String get textHint =>
      'اسحب النص لتحريكه. قرّب بإصبعين لتغيير الحجم والتدوير.';

  @override
  String get backgroundHint => 'اقطع الشخص أو الشيء، ثم نظّف الحواف.';

  @override
  String get cropRotate => 'تدوير';

  @override
  String get cropFlip => 'قلب';

  @override
  String get cropFit => 'ملاءمة';

  @override
  String get cropFill => 'ملء';

  @override
  String get cropZoom => 'تكبير';

  @override
  String get captionSize => 'الحجم';

  @override
  String get captionAngle => 'الميل';

  @override
  String get captionStraighten => 'تعديل الميل';

  @override
  String get captionClear => 'مسح النص';

  @override
  String get playSound => 'تشغيل الصوت';

  @override
  String get muteSound => 'كتم';

  @override
  String get takePhoto => 'التقاط صورة';

  @override
  String get recordVideo => 'تسجيل فيديو';

  @override
  String get choosePhotoWith => 'اختر صورة باستخدام';

  @override
  String get chooseVideoWith => 'اختر فيديو باستخدام';

  @override
  String get notAVideo => 'هذا الملف ليس فيديو.';

  @override
  String get discardTitle => 'تجاهل هذا الملصق؟';

  @override
  String get discardBody => 'لن يتم حفظ تعديلاتك.';

  @override
  String get discard => 'تجاهل';

  @override
  String get keepEditing => 'متابعة التعديل';

  @override
  String get cantEditOldVideo =>
      'صُنع هذا الملصق قبل إمكانية تعديل ملصقات الفيديو. اصنعه مجددًا من الفيديو لتتمكن من تعديله.';

  @override
  String get stickerSound => 'الصوت في الملصق';

  @override
  String get stickerSoundOn =>
      'ينقر الآخرون على الملصق في واتساب لسماعه. يحتاج إصدار واتساب من ديسمبر 2026 أو أحدث؛ الإصدارات الأقدم تعرضه بلا صوت.';

  @override
  String get stickerSoundOff => 'سيكون الملصق بلا صوت.';

  @override
  String get soundBadge => 'فيه صوت';

  @override
  String get playStickerSound => 'تشغيل الصوت';

  @override
  String get tooBigTitle => 'الحجم كبير على واتساب';

  @override
  String get tooBigVideo =>
      'حجم هذا الملصق أكبر من حد واتساب للملصقات المتحركة (500 كيلوبايت)، لذا سيرفضه واتساب.';

  @override
  String get tooBigPhoto =>
      'حجم هذا الملصق أكبر من حد واتساب للملصقات (100 كيلوبايت)، لذا سيرفضه واتساب.';

  @override
  String get tooBigHowVideo =>
      '«تصغير» يخفّض الجودة وعدد الإطارات. أو عدّله مجددًا: الجزء الأقصر أو الأهدأ من الفيديو يناسب الحد بسهولة أكبر.';

  @override
  String get tooBigHowPhoto =>
      '«تصغير» يخفّض الجودة. أو عدّله مجددًا: التكبير على تفاصيل أقل يناسب الحد بسهولة أكبر.';

  @override
  String get tooBigStillVideo =>
      'حتى بجودة أقل ما زال كبيرًا. عدّله مجددًا واختر جزءًا أقصر أو أهدأ من الفيديو.';

  @override
  String get tooBigStillPhoto =>
      'حتى بجودة أقل ما زال كبيرًا. عدّله مجددًا وكبّر على تفاصيل أقل.';

  @override
  String get editAgain => 'تعديل مجددًا';

  @override
  String get makeSmaller => 'تصغير';
}
