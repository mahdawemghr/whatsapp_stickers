// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Peely';

  @override
  String get homeTitle => 'Your\nstickers';

  @override
  String get newPack => 'New pack';

  @override
  String get defaultPackName => 'My stickers';

  @override
  String get emptyTitle => 'Make your first pack';

  @override
  String get emptyBody =>
      'Turn photos and short videos into stickers, then add them to WhatsApp.';

  @override
  String get switchLanguage => 'العربية';

  @override
  String get switchLanguageTooltip => 'Switch to Arabic';

  @override
  String stickerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stickers',
      one: '1 sticker',
      zero: 'No stickers yet',
    );
    return '$_temp0';
  }

  @override
  String animatedStickerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Animated, $count stickers',
      one: 'Animated, 1 sticker',
    );
    return '$_temp0';
  }

  @override
  String packFill(int count, int max) {
    return '$count of $max';
  }

  @override
  String packFillAnimated(int count, int max) {
    return '$count of $max, animated';
  }

  @override
  String get addedBadge => 'In WhatsApp';

  @override
  String get renamePack => 'Rename pack';

  @override
  String get deletePack => 'Delete pack';

  @override
  String get deletePackTitle => 'Delete this pack?';

  @override
  String get deletePackBody =>
      'Its stickers are removed from this phone. Stickers already added to WhatsApp stay there.';

  @override
  String get keep => 'Keep';

  @override
  String get delete => 'Delete';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get packNameTitle => 'Pack name';

  @override
  String get packNameHint => 'Office mood';

  @override
  String get packGone => 'This pack was deleted.';

  @override
  String stickerSemantics(int index, int count) {
    return 'Sticker $index of $count, open';
  }

  @override
  String get useAsIcon => 'Use as pack icon';

  @override
  String get isPackIcon => 'This is the pack icon';

  @override
  String get packIconNote =>
      'WhatsApp shows the first sticker as the pack icon.';

  @override
  String get addSticker => 'Add sticker';

  @override
  String get makingSticker => 'Making sticker';

  @override
  String needMore(int count, int min) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count more stickers. WhatsApp needs at least $min.',
      one: 'Add 1 more sticker. WhatsApp needs at least $min.',
    );
    return '$_temp0';
  }

  @override
  String get addToWhatsApp => 'Add to WhatsApp';

  @override
  String get addingToWhatsApp => 'Adding to WhatsApp';

  @override
  String get addedToWhatsApp => 'Added to WhatsApp';

  @override
  String get addedNote =>
      'Already in WhatsApp. New stickers show up there on their own.';

  @override
  String get addedToast => 'Added. Open any chat in WhatsApp to use it.';

  @override
  String get addStickerTitle => 'Add a sticker';

  @override
  String get sourceNoteAny =>
      'A pack holds either still or animated stickers, not both.';

  @override
  String get sourceNoteStill =>
      'This pack has still stickers, so videos go in a new pack.';

  @override
  String get sourceNoteAnimated =>
      'This pack is animated, so photos go in a new pack.';

  @override
  String get sourcePhoto => 'Photo';

  @override
  String get sourcePhotoDetail =>
      'Makes a still sticker. Choose from your gallery, files or any app.';

  @override
  String get sourceVideo => 'Video';

  @override
  String get sourceVideoDetail =>
      'Makes an animated sticker, up to 6 seconds. Choose from your gallery, files or any app.';

  @override
  String get cantOpenGallery =>
      'No app on this phone can open photos or videos.';

  @override
  String get cantOpenCamera =>
      'Couldn\'t open the camera. Check Peely\'s permissions in Settings.';

  @override
  String problemPackFull(int max) {
    return 'This pack is full. WhatsApp allows $max stickers per pack.';
  }

  @override
  String get problemMixedKinds =>
      'Still and animated stickers can\'t share a pack. Start a new pack for this one.';

  @override
  String get problemPhotoTooDetailed =>
      'This photo has too much detail to fit WhatsApp\'s 100 KB limit.';

  @override
  String get problemClipTooBusy =>
      'This clip is too busy to fit WhatsApp\'s 500 KB limit. Try a shorter or calmer part.';

  @override
  String get problemUnreadable =>
      'This file couldn\'t be read. Try another one.';

  @override
  String get problemNoSpace =>
      'Couldn\'t save the sticker. Check that your phone has free space.';

  @override
  String get problemStickerFailed =>
      'Couldn\'t make this sticker. Try again or pick another file.';

  @override
  String get problemDeleteFailed => 'Couldn\'t delete this pack. Try again.';

  @override
  String get problemWhatsAppMissing =>
      'WhatsApp isn\'t installed on this phone.';

  @override
  String get problemWhatsAppOld =>
      'This WhatsApp version can\'t add sticker packs. Update WhatsApp and try again.';

  @override
  String problemWhatsAppRejected(String detail) {
    return 'WhatsApp didn\'t accept this pack: $detail';
  }

  @override
  String get problemWhatsAppAndroidOnly =>
      'Adding to WhatsApp works on Android for now.';

  @override
  String get problemWhatsAppFailed => 'Couldn\'t open WhatsApp. Try again.';

  @override
  String get editTitle => 'Edit sticker';

  @override
  String get editHint =>
      'Drag the photo or the caption to move it. Pinch to resize; twist the caption to turn it. Double-tap to reset the photo.';

  @override
  String get captionHint => 'Add a caption';

  @override
  String get captionColor => 'Caption colour';

  @override
  String get whiteBorder => 'White border';

  @override
  String get trimTitle => 'Part of the video';

  @override
  String clipSeconds(String seconds) {
    return '$seconds seconds';
  }

  @override
  String clipSpeed(String speed) {
    return 'Plays $speed× faster to fit 6 seconds';
  }

  @override
  String get makeSticker => 'Make sticker';

  @override
  String get chatPreview => 'Preview in chat';

  @override
  String get chatSample => 'Look what I made 👇';

  @override
  String get removeBackground => 'Remove background';

  @override
  String get removeBackgroundNote =>
      'Keeps the main subject. Done on your phone.';

  @override
  String get removingBackground => 'Removing background';

  @override
  String get cutoutNotReady =>
      'The background tool is still downloading. Try again in a minute.';

  @override
  String get cutoutNoSubject => 'Couldn\'t find a clear subject in this photo.';

  @override
  String get cutoutUnsupported =>
      'Removing backgrounds works on Android for now.';

  @override
  String get touchUp => 'Touch up the edges';

  @override
  String get brushErase => 'Erase';

  @override
  String get brushRestore => 'Restore';

  @override
  String get brushSize => 'Brush size';

  @override
  String get brushHint => 'Paint to erase or bring back parts of the photo.';

  @override
  String get undo => 'Undo';

  @override
  String get done => 'Done';

  @override
  String get emojiTitle => 'Emoji';

  @override
  String get emojiNote =>
      'WhatsApp suggests this sticker when someone types these. Pick up to 3.';

  @override
  String stickerPosition(int index, int count) {
    return '$index of $count';
  }

  @override
  String get editSticker => 'Edit';

  @override
  String get makeIcon => 'Make icon';

  @override
  String get packIconBadge => 'Pack icon';

  @override
  String get deleteStickerTitle => 'Delete this sticker?';

  @override
  String get stickerUpdated => 'Sticker updated';

  @override
  String get cantOpenFiles => 'Couldn\'t read that file. Try another one.';

  @override
  String get notAPicture => 'That file isn\'t a photo.';

  @override
  String get toolTrim => 'Trim';

  @override
  String get toolCrop => 'Crop';

  @override
  String get toolText => 'Text';

  @override
  String get toolBackground => 'Background';

  @override
  String get trimHint =>
      'Drag the ends to pick the moment. Tap the video to play or pause.';

  @override
  String get cropHint => 'Drag to move, pinch to zoom. Double-tap to fit.';

  @override
  String get textEmptyHint => 'Type some text to add it to the sticker.';

  @override
  String get textHint => 'Drag the text to move it. Pinch to resize and turn.';

  @override
  String get backgroundHint => 'Cut out the subject, then touch up the edges.';

  @override
  String get cropRotate => 'Rotate';

  @override
  String get cropFlip => 'Flip';

  @override
  String get cropFit => 'Fit';

  @override
  String get cropFill => 'Fill';

  @override
  String get cropZoom => 'Zoom';

  @override
  String get captionSize => 'Size';

  @override
  String get captionAngle => 'Turn';

  @override
  String get captionStraighten => 'Make straight';

  @override
  String get captionClear => 'Clear text';

  @override
  String get playSound => 'Play sound';

  @override
  String get muteSound => 'Mute';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get recordVideo => 'Record video';

  @override
  String get choosePhotoWith => 'Choose a photo with';

  @override
  String get chooseVideoWith => 'Choose a video with';

  @override
  String get notAVideo => 'That file isn\'t a video.';

  @override
  String get discardTitle => 'Discard this sticker?';

  @override
  String get discardBody => 'Your changes won\'t be saved.';

  @override
  String get discard => 'Discard';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get cantEditOldVideo =>
      'This sticker was made before video stickers could be edited. Make it again from the video to edit it.';

  @override
  String get stickerSound => 'Sound in the sticker';

  @override
  String get stickerSoundOn =>
      'People tap the sticker in WhatsApp to hear it. Needs WhatsApp from December 2026 or newer; older versions show it silent.';

  @override
  String get stickerSoundOff => 'The sticker will be silent.';

  @override
  String get soundBadge => 'Has sound';

  @override
  String get playStickerSound => 'Play sound';

  @override
  String get tooBigTitle => 'Too big for WhatsApp';

  @override
  String get tooBigVideo =>
      'This sticker comes out bigger than WhatsApp\'s 500 KB limit for animated stickers, so WhatsApp would refuse it.';

  @override
  String get tooBigPhoto =>
      'This sticker comes out bigger than WhatsApp\'s 100 KB limit for stickers, so WhatsApp would refuse it.';

  @override
  String get tooBigHowVideo =>
      'Make smaller lowers the quality and frame rate. Or edit it again: a shorter or calmer part of the video fits more easily.';

  @override
  String get tooBigHowPhoto =>
      'Make smaller lowers the quality. Or edit it again: zooming in on less detail fits more easily.';

  @override
  String get tooBigStillVideo =>
      'Even at lower quality it\'s still too big. Edit it again and pick a shorter or calmer part of the video.';

  @override
  String get tooBigStillPhoto =>
      'Even at lower quality it\'s still too big. Edit it again and zoom in on less detail.';

  @override
  String get editAgain => 'Edit again';

  @override
  String get makeSmaller => 'Make smaller';
}
