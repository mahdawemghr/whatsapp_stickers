import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Peely'**
  String get appTitle;

  /// No description provided for @homeTitle.
  ///
  /// In en, this message translates to:
  /// **'Your\nstickers'**
  String get homeTitle;

  /// No description provided for @newPack.
  ///
  /// In en, this message translates to:
  /// **'New pack'**
  String get newPack;

  /// No description provided for @defaultPackName.
  ///
  /// In en, this message translates to:
  /// **'My stickers'**
  String get defaultPackName;

  /// No description provided for @emptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Make your first pack'**
  String get emptyTitle;

  /// No description provided for @emptyBody.
  ///
  /// In en, this message translates to:
  /// **'Turn photos and short videos into stickers, then add them to WhatsApp.'**
  String get emptyBody;

  /// No description provided for @switchLanguage.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get switchLanguage;

  /// No description provided for @switchLanguageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Switch to Arabic'**
  String get switchLanguageTooltip;

  /// No description provided for @stickerCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No stickers yet} =1{1 sticker} other{{count} stickers}}'**
  String stickerCount(int count);

  /// No description provided for @animatedStickerCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Animated, 1 sticker} other{Animated, {count} stickers}}'**
  String animatedStickerCount(int count);

  /// No description provided for @packFill.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max}'**
  String packFill(int count, int max);

  /// No description provided for @packFillAnimated.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max}, animated'**
  String packFillAnimated(int count, int max);

  /// No description provided for @addedBadge.
  ///
  /// In en, this message translates to:
  /// **'In WhatsApp'**
  String get addedBadge;

  /// No description provided for @renamePack.
  ///
  /// In en, this message translates to:
  /// **'Rename pack'**
  String get renamePack;

  /// No description provided for @deletePack.
  ///
  /// In en, this message translates to:
  /// **'Delete pack'**
  String get deletePack;

  /// No description provided for @deletePackTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this pack?'**
  String get deletePackTitle;

  /// No description provided for @deletePackBody.
  ///
  /// In en, this message translates to:
  /// **'Its stickers are removed from this phone. Stickers already added to WhatsApp stay there.'**
  String get deletePackBody;

  /// No description provided for @keep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get keep;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @packNameTitle.
  ///
  /// In en, this message translates to:
  /// **'Pack name'**
  String get packNameTitle;

  /// No description provided for @packNameHint.
  ///
  /// In en, this message translates to:
  /// **'Office mood'**
  String get packNameHint;

  /// No description provided for @packGone.
  ///
  /// In en, this message translates to:
  /// **'This pack was deleted.'**
  String get packGone;

  /// No description provided for @stickerSemantics.
  ///
  /// In en, this message translates to:
  /// **'Sticker {index} of {count}, open'**
  String stickerSemantics(int index, int count);

  /// No description provided for @useAsIcon.
  ///
  /// In en, this message translates to:
  /// **'Use as pack icon'**
  String get useAsIcon;

  /// No description provided for @isPackIcon.
  ///
  /// In en, this message translates to:
  /// **'This is the pack icon'**
  String get isPackIcon;

  /// No description provided for @packIconNote.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp shows the first sticker as the pack icon.'**
  String get packIconNote;

  /// No description provided for @addSticker.
  ///
  /// In en, this message translates to:
  /// **'Add sticker'**
  String get addSticker;

  /// No description provided for @makingSticker.
  ///
  /// In en, this message translates to:
  /// **'Making sticker'**
  String get makingSticker;

  /// No description provided for @needMore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Add 1 more sticker. WhatsApp needs at least {min}.} other{Add {count} more stickers. WhatsApp needs at least {min}.}}'**
  String needMore(int count, int min);

  /// No description provided for @addToWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'Add to WhatsApp'**
  String get addToWhatsApp;

  /// No description provided for @addingToWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'Adding to WhatsApp'**
  String get addingToWhatsApp;

  /// No description provided for @addedToWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'Added to WhatsApp'**
  String get addedToWhatsApp;

  /// No description provided for @addedNote.
  ///
  /// In en, this message translates to:
  /// **'Already in WhatsApp. New stickers show up there on their own.'**
  String get addedNote;

  /// No description provided for @addedToast.
  ///
  /// In en, this message translates to:
  /// **'Added. Open any chat in WhatsApp to use it.'**
  String get addedToast;

  /// No description provided for @addStickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a sticker'**
  String get addStickerTitle;

  /// No description provided for @sourceNoteAny.
  ///
  /// In en, this message translates to:
  /// **'A pack holds either still or animated stickers, not both.'**
  String get sourceNoteAny;

  /// No description provided for @sourceNoteStill.
  ///
  /// In en, this message translates to:
  /// **'This pack has still stickers, so videos go in a new pack.'**
  String get sourceNoteStill;

  /// No description provided for @sourceNoteAnimated.
  ///
  /// In en, this message translates to:
  /// **'This pack is animated, so photos go in a new pack.'**
  String get sourceNoteAnimated;

  /// No description provided for @sourcePhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get sourcePhoto;

  /// No description provided for @sourcePhotoDetail.
  ///
  /// In en, this message translates to:
  /// **'Makes a still sticker. Choose from your gallery, files or any app.'**
  String get sourcePhotoDetail;

  /// No description provided for @sourceVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get sourceVideo;

  /// No description provided for @sourceVideoDetail.
  ///
  /// In en, this message translates to:
  /// **'Makes an animated sticker, up to 6 seconds. Choose from your gallery, files or any app.'**
  String get sourceVideoDetail;

  /// No description provided for @cantOpenGallery.
  ///
  /// In en, this message translates to:
  /// **'No app on this phone can open photos or videos.'**
  String get cantOpenGallery;

  /// No description provided for @cantOpenCamera.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the camera. Check Peely\'s permissions in Settings.'**
  String get cantOpenCamera;

  /// No description provided for @problemPackFull.
  ///
  /// In en, this message translates to:
  /// **'This pack is full. WhatsApp allows {max} stickers per pack.'**
  String problemPackFull(int max);

  /// No description provided for @problemMixedKinds.
  ///
  /// In en, this message translates to:
  /// **'Still and animated stickers can\'t share a pack. Start a new pack for this one.'**
  String get problemMixedKinds;

  /// No description provided for @problemPhotoTooDetailed.
  ///
  /// In en, this message translates to:
  /// **'This photo has too much detail to fit WhatsApp\'s 100 KB limit.'**
  String get problemPhotoTooDetailed;

  /// No description provided for @problemClipTooBusy.
  ///
  /// In en, this message translates to:
  /// **'This clip is too busy to fit WhatsApp\'s 500 KB limit. Try a shorter or calmer part.'**
  String get problemClipTooBusy;

  /// No description provided for @problemUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This file couldn\'t be read. Try another one.'**
  String get problemUnreadable;

  /// No description provided for @problemNoSpace.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the sticker. Check that your phone has free space.'**
  String get problemNoSpace;

  /// No description provided for @problemStickerFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t make this sticker. Try again or pick another file.'**
  String get problemStickerFailed;

  /// No description provided for @problemDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete this pack. Try again.'**
  String get problemDeleteFailed;

  /// No description provided for @problemWhatsAppMissing.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp isn\'t installed on this phone.'**
  String get problemWhatsAppMissing;

  /// No description provided for @problemWhatsAppOld.
  ///
  /// In en, this message translates to:
  /// **'This WhatsApp version can\'t add sticker packs. Update WhatsApp and try again.'**
  String get problemWhatsAppOld;

  /// No description provided for @problemWhatsAppRejected.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp didn\'t accept this pack: {detail}'**
  String problemWhatsAppRejected(String detail);

  /// No description provided for @problemWhatsAppAndroidOnly.
  ///
  /// In en, this message translates to:
  /// **'Adding to WhatsApp works on Android for now.'**
  String get problemWhatsAppAndroidOnly;

  /// No description provided for @problemWhatsAppFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open WhatsApp. Try again.'**
  String get problemWhatsAppFailed;

  /// No description provided for @editTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit sticker'**
  String get editTitle;

  /// No description provided for @editHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the photo or the caption to move it. Pinch to resize; twist the caption to turn it. Double-tap to reset the photo.'**
  String get editHint;

  /// No description provided for @captionHint.
  ///
  /// In en, this message translates to:
  /// **'Add a caption'**
  String get captionHint;

  /// No description provided for @captionColor.
  ///
  /// In en, this message translates to:
  /// **'Caption colour'**
  String get captionColor;

  /// No description provided for @whiteBorder.
  ///
  /// In en, this message translates to:
  /// **'White border'**
  String get whiteBorder;

  /// No description provided for @trimTitle.
  ///
  /// In en, this message translates to:
  /// **'Part of the video'**
  String get trimTitle;

  /// No description provided for @clipSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds} seconds'**
  String clipSeconds(String seconds);

  /// No description provided for @clipSpeed.
  ///
  /// In en, this message translates to:
  /// **'Plays {speed}× faster to fit 6 seconds'**
  String clipSpeed(String speed);

  /// No description provided for @makeSticker.
  ///
  /// In en, this message translates to:
  /// **'Make sticker'**
  String get makeSticker;

  /// No description provided for @chatPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview in chat'**
  String get chatPreview;

  /// No description provided for @chatSample.
  ///
  /// In en, this message translates to:
  /// **'Look what I made 👇'**
  String get chatSample;

  /// No description provided for @removeBackground.
  ///
  /// In en, this message translates to:
  /// **'Remove background'**
  String get removeBackground;

  /// No description provided for @removeBackgroundNote.
  ///
  /// In en, this message translates to:
  /// **'Keeps the main subject. Done on your phone.'**
  String get removeBackgroundNote;

  /// No description provided for @removingBackground.
  ///
  /// In en, this message translates to:
  /// **'Removing background'**
  String get removingBackground;

  /// No description provided for @cutoutNotReady.
  ///
  /// In en, this message translates to:
  /// **'The background tool is still downloading. Try again in a minute.'**
  String get cutoutNotReady;

  /// No description provided for @cutoutNoSubject.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t find a clear subject in this photo.'**
  String get cutoutNoSubject;

  /// No description provided for @cutoutUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Removing backgrounds works on Android for now.'**
  String get cutoutUnsupported;

  /// No description provided for @touchUp.
  ///
  /// In en, this message translates to:
  /// **'Touch up the edges'**
  String get touchUp;

  /// No description provided for @brushErase.
  ///
  /// In en, this message translates to:
  /// **'Erase'**
  String get brushErase;

  /// No description provided for @brushRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get brushRestore;

  /// No description provided for @brushSize.
  ///
  /// In en, this message translates to:
  /// **'Brush size'**
  String get brushSize;

  /// No description provided for @brushHint.
  ///
  /// In en, this message translates to:
  /// **'Paint to erase or bring back parts of the photo.'**
  String get brushHint;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @emojiTitle.
  ///
  /// In en, this message translates to:
  /// **'Emoji'**
  String get emojiTitle;

  /// No description provided for @emojiNote.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp suggests this sticker when someone types these. Pick up to 3.'**
  String get emojiNote;

  /// No description provided for @stickerPosition.
  ///
  /// In en, this message translates to:
  /// **'{index} of {count}'**
  String stickerPosition(int index, int count);

  /// No description provided for @editSticker.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editSticker;

  /// No description provided for @makeIcon.
  ///
  /// In en, this message translates to:
  /// **'Make icon'**
  String get makeIcon;

  /// No description provided for @packIconBadge.
  ///
  /// In en, this message translates to:
  /// **'Pack icon'**
  String get packIconBadge;

  /// No description provided for @deleteStickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this sticker?'**
  String get deleteStickerTitle;

  /// No description provided for @stickerUpdated.
  ///
  /// In en, this message translates to:
  /// **'Sticker updated'**
  String get stickerUpdated;

  /// No description provided for @cantOpenFiles.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read that file. Try another one.'**
  String get cantOpenFiles;

  /// No description provided for @notAPicture.
  ///
  /// In en, this message translates to:
  /// **'That file isn\'t a photo.'**
  String get notAPicture;

  /// No description provided for @toolTrim.
  ///
  /// In en, this message translates to:
  /// **'Trim'**
  String get toolTrim;

  /// No description provided for @toolCrop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get toolCrop;

  /// No description provided for @toolText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get toolText;

  /// No description provided for @toolBackground.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get toolBackground;

  /// No description provided for @trimHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the ends to pick the moment. Tap the video to play or pause.'**
  String get trimHint;

  /// No description provided for @cropHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to move, pinch to zoom. Double-tap to fit.'**
  String get cropHint;

  /// No description provided for @textEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Type some text to add it to the sticker.'**
  String get textEmptyHint;

  /// No description provided for @textHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the text to move it. Pinch to resize and turn.'**
  String get textHint;

  /// No description provided for @backgroundHint.
  ///
  /// In en, this message translates to:
  /// **'Cut out the subject, then touch up the edges.'**
  String get backgroundHint;

  /// No description provided for @cropRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get cropRotate;

  /// No description provided for @cropFlip.
  ///
  /// In en, this message translates to:
  /// **'Flip'**
  String get cropFlip;

  /// No description provided for @cropFit.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get cropFit;

  /// No description provided for @cropFill.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get cropFill;

  /// No description provided for @cropZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get cropZoom;

  /// No description provided for @captionSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get captionSize;

  /// No description provided for @captionAngle.
  ///
  /// In en, this message translates to:
  /// **'Turn'**
  String get captionAngle;

  /// No description provided for @captionStraighten.
  ///
  /// In en, this message translates to:
  /// **'Make straight'**
  String get captionStraighten;

  /// No description provided for @captionClear.
  ///
  /// In en, this message translates to:
  /// **'Clear text'**
  String get captionClear;

  /// No description provided for @playSound.
  ///
  /// In en, this message translates to:
  /// **'Play sound'**
  String get playSound;

  /// No description provided for @muteSound.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get muteSound;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @recordVideo.
  ///
  /// In en, this message translates to:
  /// **'Record video'**
  String get recordVideo;

  /// No description provided for @choosePhotoWith.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo with'**
  String get choosePhotoWith;

  /// No description provided for @chooseVideoWith.
  ///
  /// In en, this message translates to:
  /// **'Choose a video with'**
  String get chooseVideoWith;

  /// No description provided for @notAVideo.
  ///
  /// In en, this message translates to:
  /// **'That file isn\'t a video.'**
  String get notAVideo;

  /// No description provided for @discardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this sticker?'**
  String get discardTitle;

  /// No description provided for @discardBody.
  ///
  /// In en, this message translates to:
  /// **'Your changes won\'t be saved.'**
  String get discardBody;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @cantEditOldVideo.
  ///
  /// In en, this message translates to:
  /// **'This sticker was made before video stickers could be edited. Make it again from the video to edit it.'**
  String get cantEditOldVideo;

  /// No description provided for @stickerSound.
  ///
  /// In en, this message translates to:
  /// **'Sound in the sticker'**
  String get stickerSound;

  /// No description provided for @stickerSoundOn.
  ///
  /// In en, this message translates to:
  /// **'People tap the sticker in WhatsApp to hear it. Needs WhatsApp from December 2026 or newer; older versions show it silent.'**
  String get stickerSoundOn;

  /// No description provided for @stickerSoundOff.
  ///
  /// In en, this message translates to:
  /// **'The sticker will be silent.'**
  String get stickerSoundOff;

  /// No description provided for @soundBadge.
  ///
  /// In en, this message translates to:
  /// **'Has sound'**
  String get soundBadge;

  /// No description provided for @playStickerSound.
  ///
  /// In en, this message translates to:
  /// **'Play sound'**
  String get playStickerSound;

  /// No description provided for @tooBigTitle.
  ///
  /// In en, this message translates to:
  /// **'Too big for WhatsApp'**
  String get tooBigTitle;

  /// No description provided for @tooBigVideo.
  ///
  /// In en, this message translates to:
  /// **'This sticker comes out bigger than WhatsApp\'s 500 KB limit for animated stickers, so WhatsApp would refuse it.'**
  String get tooBigVideo;

  /// No description provided for @tooBigPhoto.
  ///
  /// In en, this message translates to:
  /// **'This sticker comes out bigger than WhatsApp\'s 100 KB limit for stickers, so WhatsApp would refuse it.'**
  String get tooBigPhoto;

  /// No description provided for @tooBigHowVideo.
  ///
  /// In en, this message translates to:
  /// **'Make smaller lowers the quality and frame rate. Or edit it again: a shorter or calmer part of the video fits more easily.'**
  String get tooBigHowVideo;

  /// No description provided for @tooBigHowPhoto.
  ///
  /// In en, this message translates to:
  /// **'Make smaller lowers the quality. Or edit it again: zooming in on less detail fits more easily.'**
  String get tooBigHowPhoto;

  /// No description provided for @tooBigStillVideo.
  ///
  /// In en, this message translates to:
  /// **'Even at lower quality it\'s still too big. Edit it again and pick a shorter or calmer part of the video.'**
  String get tooBigStillVideo;

  /// No description provided for @tooBigStillPhoto.
  ///
  /// In en, this message translates to:
  /// **'Even at lower quality it\'s still too big. Edit it again and zoom in on less detail.'**
  String get tooBigStillPhoto;

  /// No description provided for @editAgain.
  ///
  /// In en, this message translates to:
  /// **'Edit again'**
  String get editAgain;

  /// No description provided for @makeSmaller.
  ///
  /// In en, this message translates to:
  /// **'Make smaller'**
  String get makeSmaller;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return L10nAr();
    case 'en':
      return L10nEn();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
