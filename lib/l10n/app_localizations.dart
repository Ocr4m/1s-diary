import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[delegate, ...GlobalMaterialLocalizations.delegates];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('de'), Locale('en')];

  /// The app's name, shown in the app bar and the task switcher.
  ///
  /// In en, this message translates to:
  /// **'1s Diary'**
  String get appTitle;

  /// The home title after the app icon, which stands for "1s": together they read as the app's name, so it stays "Diary" in every language.
  ///
  /// In en, this message translates to:
  /// **'Diary'**
  String get homeTitleAfterMark;

  /// No description provided for @homeNewMonth.
  ///
  /// In en, this message translates to:
  /// **'New month'**
  String get homeNewMonth;

  /// No description provided for @homeLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your months.'**
  String get homeLoadError;

  /// No description provided for @homeAskForChildTitle.
  ///
  /// In en, this message translates to:
  /// **'Who is the diary for?'**
  String get homeAskForChildTitle;

  /// No description provided for @homeAskForChildMessage.
  ///
  /// In en, this message translates to:
  /// **'Add a child to start their one-second-a-day diary.'**
  String get homeAskForChildMessage;

  /// No description provided for @homeAddChild.
  ///
  /// In en, this message translates to:
  /// **'Add a child'**
  String get homeAddChild;

  /// No description provided for @homeFirstMonthTitle.
  ///
  /// In en, this message translates to:
  /// **'Start your first month'**
  String get homeFirstMonthTitle;

  /// No description provided for @homeFirstMonthHint.
  ///
  /// In en, this message translates to:
  /// **'Select photos and videos in your Gallery, Google Photos or WhatsApp and share them to 1s Diary.'**
  String get homeFirstMonthHint;

  /// No description provided for @homeMonthOptionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Month options'**
  String get homeMonthOptionsTooltip;

  /// No description provided for @homeRemoveMonth.
  ///
  /// In en, this message translates to:
  /// **'Remove month'**
  String get homeRemoveMonth;

  /// No description provided for @homeMonthRemoved.
  ///
  /// In en, this message translates to:
  /// **'{month} removed'**
  String homeMonthRemoved(String month);

  /// No description provided for @homeMenuTooltip.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get homeMenuTooltip;

  /// No description provided for @pillDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get pillDone;

  /// No description provided for @pillShared.
  ///
  /// In en, this message translates to:
  /// **'Shared ✓'**
  String get pillShared;

  /// No description provided for @pillSharedSpoken.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get pillSharedSpoken;

  /// No description provided for @homeFilledCountSemantics.
  ///
  /// In en, this message translates to:
  /// **'{filled} of {total} days filled'**
  String homeFilledCountSemantics(int filled, int total);

  /// No description provided for @pillRendered.
  ///
  /// In en, this message translates to:
  /// **'Rendered'**
  String get pillRendered;

  /// No description provided for @pillReadyToRender.
  ///
  /// In en, this message translates to:
  /// **'Ready to render'**
  String get pillReadyToRender;

  /// No description provided for @pillDaysOpen.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} day open} other{{count} days open}}'**
  String pillDaysOpen(int count);

  /// No description provided for @pillAllFilled.
  ///
  /// In en, this message translates to:
  /// **'All filled'**
  String get pillAllFilled;

  /// No description provided for @homeFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish · frees {size}'**
  String homeFinish(String size);

  /// No description provided for @homeFreesTotal.
  ///
  /// In en, this message translates to:
  /// **'frees {total}'**
  String homeFreesTotal(String total);

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @newMonthDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'Every child gets this month. You add their photos and videos next.'**
  String get newMonthDialogMessage;

  /// No description provided for @newMonthStarted.
  ///
  /// In en, this message translates to:
  /// **'{month} · started'**
  String newMonthStarted(String month);

  /// No description provided for @newMonthStart.
  ///
  /// In en, this message translates to:
  /// **'Start month'**
  String get newMonthStart;

  /// No description provided for @actionFailed.
  ///
  /// In en, this message translates to:
  /// **'That didn\'t work. Please try again.'**
  String get actionFailed;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get commonAdd;

  /// No description provided for @commonDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get commonDiscard;

  /// No description provided for @commonUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get commonUndo;

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get commonName;

  /// No description provided for @statusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusDraft;

  /// No description provided for @statusRendered.
  ///
  /// In en, this message translates to:
  /// **'Rendered'**
  String get statusRendered;

  /// No description provided for @statusExported.
  ///
  /// In en, this message translates to:
  /// **'Exported'**
  String get statusExported;

  /// No description provided for @statusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get statusDone;

  /// No description provided for @kindVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get kindVideo;

  /// No description provided for @kindMotionPhoto.
  ///
  /// In en, this message translates to:
  /// **'Motion photo'**
  String get kindMotionPhoto;

  /// No description provided for @kindPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get kindPhoto;

  /// No description provided for @dayStatusVideo.
  ///
  /// In en, this message translates to:
  /// **'video'**
  String get dayStatusVideo;

  /// No description provided for @dayStatusMotionPhoto.
  ///
  /// In en, this message translates to:
  /// **'motion photo'**
  String get dayStatusMotionPhoto;

  /// No description provided for @dayStatusPhoto.
  ///
  /// In en, this message translates to:
  /// **'photo'**
  String get dayStatusPhoto;

  /// No description provided for @dayStatusBorrowed.
  ///
  /// In en, this message translates to:
  /// **'borrowed'**
  String get dayStatusBorrowed;

  /// No description provided for @dayStatusEmpty.
  ///
  /// In en, this message translates to:
  /// **'empty'**
  String get dayStatusEmpty;

  /// No description provided for @daySemantics.
  ///
  /// In en, this message translates to:
  /// **'{day}, {status}{spares, plural, =0{} other{, {spares} spare}}'**
  String daySemantics(int day, String status, int spares);

  /// No description provided for @monthTitleFallback.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get monthTitleFallback;

  /// No description provided for @monthLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this month.'**
  String get monthLoadError;

  /// No description provided for @monthActionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Month actions'**
  String get monthActionsTooltip;

  /// No description provided for @monthAddMore.
  ///
  /// In en, this message translates to:
  /// **'Add more items'**
  String get monthAddMore;

  /// No description provided for @monthMarkDone.
  ///
  /// In en, this message translates to:
  /// **'Mark done'**
  String get monthMarkDone;

  /// No description provided for @monthDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'This month is done'**
  String get monthDoneTitle;

  /// No description provided for @monthDoneEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'It has no photos or videos.'**
  String get monthDoneEmptyMessage;

  /// No description provided for @monthEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No photos or videos yet'**
  String get monthEmptyTitle;

  /// No description provided for @monthEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Share this month\'s photos and videos from your Gallery, Google Photos or WhatsApp.'**
  String get monthEmptyMessage;

  /// No description provided for @monthAddPhotos.
  ///
  /// In en, this message translates to:
  /// **'Add photos & videos'**
  String get monthAddPhotos;

  /// No description provided for @monthAddPhotosFor.
  ///
  /// In en, this message translates to:
  /// **'Add photos & videos for {name}'**
  String monthAddPhotosFor(String name);

  /// No description provided for @monthFilled.
  ///
  /// In en, this message translates to:
  /// **'{filled}/{total} filled'**
  String monthFilled(int filled, int total);

  /// No description provided for @monthPreviewVideo.
  ///
  /// In en, this message translates to:
  /// **'Preview video'**
  String get monthPreviewVideo;

  /// No description provided for @monthCreateVideo.
  ///
  /// In en, this message translates to:
  /// **'Create video'**
  String get monthCreateVideo;

  /// No description provided for @monthWatchVideo.
  ///
  /// In en, this message translates to:
  /// **'Watch video'**
  String get monthWatchVideo;

  /// No description provided for @monthAllDaysFilled.
  ///
  /// In en, this message translates to:
  /// **'All days filled'**
  String get monthAllDaysFilled;

  /// No description provided for @monthDaysOpenLine.
  ///
  /// In en, this message translates to:
  /// **'{open, plural, =0{Nothing open} one{{open} day still open} other{{open} days still open}}{toCome, plural, =0{} other{ · {toCome} to come}}'**
  String monthDaysOpenLine(int open, int toCome);

  /// No description provided for @dayPhaseOpen.
  ///
  /// In en, this message translates to:
  /// **'open'**
  String get dayPhaseOpen;

  /// No description provided for @dayPhaseLeftEmpty.
  ///
  /// In en, this message translates to:
  /// **'left empty'**
  String get dayPhaseLeftEmpty;

  /// No description provided for @dayPhaseToCome.
  ///
  /// In en, this message translates to:
  /// **'to come'**
  String get dayPhaseToCome;

  /// No description provided for @daySemanticsToday.
  ///
  /// In en, this message translates to:
  /// **'{label}, today'**
  String daySemanticsToday(String label);

  /// No description provided for @monthMarkDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Mark {month} as done?'**
  String monthMarkDoneTitle(String month);

  /// No description provided for @monthMarkDoneMessage.
  ///
  /// In en, this message translates to:
  /// **'This frees {storage} on this device by deleting the month\'s downloaded photos and videos. The month can\'t be edited afterwards.'**
  String monthMarkDoneMessage(String storage);

  /// No description provided for @monthMarkDoneWithVideoMessage.
  ///
  /// In en, this message translates to:
  /// **'This frees {storage} on this device by deleting the month\'s downloaded photos and videos and its rendered video. The month can\'t be edited afterwards.'**
  String monthMarkDoneWithVideoMessage(String storage);

  /// No description provided for @monthVideoNotExported.
  ///
  /// In en, this message translates to:
  /// **'Its video has not been exported yet: use \"Save to device\" first to keep it.'**
  String get monthVideoNotExported;

  /// No description provided for @monthVideoNotRendered.
  ///
  /// In en, this message translates to:
  /// **'Its video has not been rendered yet.'**
  String get monthVideoNotRendered;

  /// No description provided for @monthDiscarded.
  ///
  /// In en, this message translates to:
  /// **'{month} discarded'**
  String monthDiscarded(String month);

  /// No description provided for @monthDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard {month}?'**
  String monthDiscardTitle(String month);

  /// No description provided for @monthDiscardMessage.
  ///
  /// In en, this message translates to:
  /// **'This deletes the month\'s plan and its downloaded files ({storage}). The originals in your other apps stay untouched.'**
  String monthDiscardMessage(String storage);

  /// No description provided for @borrowTitle.
  ///
  /// In en, this message translates to:
  /// **'Borrow for {day}'**
  String borrowTitle(String day);

  /// No description provided for @borrowNone.
  ///
  /// In en, this message translates to:
  /// **'There are no items from other days.'**
  String get borrowNone;

  /// No description provided for @borrowNearest.
  ///
  /// In en, this message translates to:
  /// **'Nearest days first.'**
  String get borrowNearest;

  /// No description provided for @borrowUsedOn.
  ///
  /// In en, this message translates to:
  /// **'used on {day}'**
  String borrowUsedOn(String day);

  /// No description provided for @borrowDaysAway.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, one{1 day away} other{{days} days away}}'**
  String borrowDaysAway(int days);

  /// No description provided for @childrenTitle.
  ///
  /// In en, this message translates to:
  /// **'Children'**
  String get childrenTitle;

  /// No description provided for @childrenEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No children yet'**
  String get childrenEmptyTitle;

  /// No description provided for @childrenEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Add a child to start their diary.'**
  String get childrenEmptyMessage;

  /// No description provided for @childrenLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the children.'**
  String get childrenLoadError;

  /// No description provided for @childrenAdd.
  ///
  /// In en, this message translates to:
  /// **'Add child'**
  String get childrenAdd;

  /// No description provided for @childrenRename.
  ///
  /// In en, this message translates to:
  /// **'Rename child'**
  String get childrenRename;

  /// No description provided for @shareHint.
  ///
  /// In en, this message translates to:
  /// **'Select items in your Gallery, Google Photos or WhatsApp and share them to 1s Diary.'**
  String get shareHint;

  /// No description provided for @openGooglePhotos.
  ///
  /// In en, this message translates to:
  /// **'Open Google Photos'**
  String get openGooglePhotos;

  /// No description provided for @googlePhotosMissing.
  ///
  /// In en, this message translates to:
  /// **'Google Photos isn\'t installed.'**
  String get googlePhotosMissing;

  /// No description provided for @dayEmpty.
  ///
  /// In en, this message translates to:
  /// **'No photo or video this day – borrow one'**
  String get dayEmpty;

  /// No description provided for @dayEmptyDone.
  ///
  /// In en, this message translates to:
  /// **'No photo or video this day'**
  String get dayEmptyDone;

  /// No description provided for @dayLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this day.'**
  String get dayLoadError;

  /// No description provided for @dayMonthDoneSnack.
  ///
  /// In en, this message translates to:
  /// **'This month is done and can no longer be changed'**
  String get dayMonthDoneSnack;

  /// No description provided for @daySaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save'**
  String get daySaveFailed;

  /// No description provided for @dayDiscardChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved change?'**
  String get dayDiscardChangeTitle;

  /// No description provided for @dayDiscardChangeMessage.
  ///
  /// In en, this message translates to:
  /// **'The last change couldn\'t be saved.'**
  String get dayDiscardChangeMessage;

  /// No description provided for @dayStay.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get dayStay;

  /// No description provided for @dayStaysEmpty.
  ///
  /// In en, this message translates to:
  /// **'It stays empty until you choose an item.'**
  String get dayStaysEmpty;

  /// No description provided for @dayBorrow.
  ///
  /// In en, this message translates to:
  /// **'Borrow…'**
  String get dayBorrow;

  /// No description provided for @dayBorrowedFrom.
  ///
  /// In en, this message translates to:
  /// **'borrowed from {day}'**
  String dayBorrowedFrom(String day);

  /// No description provided for @dayChosenSecond.
  ///
  /// In en, this message translates to:
  /// **'Chosen second'**
  String get dayChosenSecond;

  /// No description provided for @dayCropPosition.
  ///
  /// In en, this message translates to:
  /// **'Crop position'**
  String get dayCropPosition;

  /// No description provided for @dayDragToFrame.
  ///
  /// In en, this message translates to:
  /// **'Drag to frame'**
  String get dayDragToFrame;

  /// No description provided for @dayBarPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous day: {day}'**
  String dayBarPrevious(String day);

  /// No description provided for @dayBarNext.
  ///
  /// In en, this message translates to:
  /// **'Next day: {day}'**
  String dayBarNext(String day);

  /// No description provided for @dayOtherItems.
  ///
  /// In en, this message translates to:
  /// **'Clips from this day'**
  String get dayOtherItems;

  /// No description provided for @dayNoOtherItems.
  ///
  /// In en, this message translates to:
  /// **'Nothing else was captured on this day.'**
  String get dayNoOtherItems;

  /// No description provided for @dayChosenForThisDay.
  ///
  /// In en, this message translates to:
  /// **'In the video'**
  String get dayChosenForThisDay;

  /// No description provided for @dayNotUsed.
  ///
  /// In en, this message translates to:
  /// **'Not used'**
  String get dayNotUsed;

  /// No description provided for @daySendToEmptyDay.
  ///
  /// In en, this message translates to:
  /// **'Send to empty day'**
  String get daySendToEmptyDay;

  /// No description provided for @dayAlreadyUsedOn.
  ///
  /// In en, this message translates to:
  /// **'Already used on {day}'**
  String dayAlreadyUsedOn(String day);

  /// No description provided for @dayClear.
  ///
  /// In en, this message translates to:
  /// **'Clear day'**
  String get dayClear;

  /// No description provided for @dayCleared.
  ///
  /// In en, this message translates to:
  /// **'Day cleared'**
  String get dayCleared;

  /// No description provided for @dayDoneNote.
  ///
  /// In en, this message translates to:
  /// **'Its days can no longer be changed.'**
  String get dayDoneNote;

  /// No description provided for @daySendDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Send to an empty day'**
  String get daySendDialogTitle;

  /// No description provided for @dateUncertain.
  ///
  /// In en, this message translates to:
  /// **'Date uncertain'**
  String get dateUncertain;

  /// No description provided for @daySemanticsDateUncertain.
  ///
  /// In en, this message translates to:
  /// **'{label}, date uncertain'**
  String daySemanticsDateUncertain(String label);

  /// No description provided for @dayDateUncertainExplanation.
  ///
  /// In en, this message translates to:
  /// **'This date may be the day the file was sent or saved, not the day it was taken.'**
  String get dayDateUncertainExplanation;

  /// No description provided for @dayDateIsRight.
  ///
  /// In en, this message translates to:
  /// **'Date is right'**
  String get dayDateIsRight;

  /// No description provided for @dayChangeDate.
  ///
  /// In en, this message translates to:
  /// **'Change date…'**
  String get dayChangeDate;

  /// No description provided for @dayPickDateHelp.
  ///
  /// In en, this message translates to:
  /// **'When was this taken?'**
  String get dayPickDateHelp;

  /// No description provided for @dayMovedTo.
  ///
  /// In en, this message translates to:
  /// **'Moved to {day}'**
  String dayMovedTo(String day);

  /// No description provided for @dayMoveTargetDone.
  ///
  /// In en, this message translates to:
  /// **'That month is done, so nothing can be moved into it.'**
  String get dayMoveTargetDone;

  /// No description provided for @dayDateChangeFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t change the date. Please try again.'**
  String get dayDateChangeFailed;

  /// No description provided for @dayItemMenu.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get dayItemMenu;

  /// No description provided for @dayRemoveItem.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get dayRemoveItem;

  /// No description provided for @dayRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get dayRemoved;

  /// No description provided for @dayRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t remove it. Please try again.'**
  String get dayRemoveFailed;

  /// No description provided for @renderTitle.
  ///
  /// In en, this message translates to:
  /// **'Render'**
  String get renderTitle;

  /// No description provided for @renderAgain.
  ///
  /// In en, this message translates to:
  /// **'Render again'**
  String get renderAgain;

  /// No description provided for @renderWait.
  ///
  /// In en, this message translates to:
  /// **'Rendering… please wait'**
  String get renderWait;

  /// No description provided for @renderDoneMessage.
  ///
  /// In en, this message translates to:
  /// **'Its downloaded files were removed, so it can no longer be rendered.'**
  String get renderDoneMessage;

  /// No description provided for @renderRendering.
  ///
  /// In en, this message translates to:
  /// **'Rendering the video…'**
  String get renderRendering;

  /// No description provided for @otherAppsMeanwhile.
  ///
  /// In en, this message translates to:
  /// **'You can use other apps meanwhile.'**
  String get otherAppsMeanwhile;

  /// No description provided for @workProgressChannel.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get workProgressChannel;

  /// No description provided for @workResultChannel.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get workResultChannel;

  /// No description provided for @renderNotificationDone.
  ///
  /// In en, this message translates to:
  /// **'Tap to watch it.'**
  String get renderNotificationDone;

  /// No description provided for @renderNotificationFailed.
  ///
  /// In en, this message translates to:
  /// **'The video couldn\'t be made. Open 1s Diary to try again.'**
  String get renderNotificationFailed;

  /// No description provided for @renderOldVideoKept.
  ///
  /// In en, this message translates to:
  /// **'Your previous video is still there.'**
  String get renderOldVideoKept;

  /// No description provided for @renderWatchOldVideo.
  ///
  /// In en, this message translates to:
  /// **'Watch previous video'**
  String get renderWatchOldVideo;

  /// No description provided for @renderBackToEdit.
  ///
  /// In en, this message translates to:
  /// **'Back to edit'**
  String get renderBackToEdit;

  /// No description provided for @renderShare.
  ///
  /// In en, this message translates to:
  /// **'Share…'**
  String get renderShare;

  /// No description provided for @renderSaveToPhone.
  ///
  /// In en, this message translates to:
  /// **'Save to device'**
  String get renderSaveToPhone;

  /// No description provided for @renderPreviewFailed.
  ///
  /// In en, this message translates to:
  /// **'The preview cannot be played, but the video can still be shared.'**
  String get renderPreviewFailed;

  /// No description provided for @renderMonthGone.
  ///
  /// In en, this message translates to:
  /// **'This month no longer exists.'**
  String get renderMonthGone;

  /// No description provided for @renderNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing to render yet: no day of this month has a clip or photo.'**
  String get renderNothing;

  /// No description provided for @renderFailed.
  ///
  /// In en, this message translates to:
  /// **'Rendering failed. Try again.'**
  String get renderFailed;

  /// No description provided for @renderNoRoom.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t make room for the video. Free some space and try again.'**
  String get renderNoRoom;

  /// No description provided for @renderUnrenderable.
  ///
  /// In en, this message translates to:
  /// **'This month can\'t be rendered: a video file is missing. Share the month\'s videos again.'**
  String get renderUnrenderable;

  /// No description provided for @renderShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the share sheet. Please try again.'**
  String get renderShareFailed;

  /// No description provided for @renderSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the video. Check that 1s Diary may access photos and videos, then try again.'**
  String get renderSaveFailed;

  /// No description provided for @renderSharedOn.
  ///
  /// In en, this message translates to:
  /// **'Shared on {date}'**
  String renderSharedOn(String date);

  /// No description provided for @renderSavedOn.
  ///
  /// In en, this message translates to:
  /// **'Saved on {date}'**
  String renderSavedOn(String date);

  /// No description provided for @renderSharedNoDate.
  ///
  /// In en, this message translates to:
  /// **'Shared ✓'**
  String get renderSharedNoDate;

  /// No description provided for @renderFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish {month} · frees {size}'**
  String renderFinish(String month, String size);

  /// No description provided for @renderReady.
  ///
  /// In en, this message translates to:
  /// **'{month} is ready 🎉'**
  String renderReady(String month);

  /// The ready moment after rendering a month that is not over yet: the video is only a preview.
  ///
  /// In en, this message translates to:
  /// **'Preview is ready 🎉'**
  String get renderPreviewReady;

  /// No description provided for @renderPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get renderPause;

  /// No description provided for @renderPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get renderPlay;

  /// No description provided for @renderMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get renderMute;

  /// No description provided for @renderUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get renderUnmute;

  /// No description provided for @renderScrub.
  ///
  /// In en, this message translates to:
  /// **'Position in the video'**
  String get renderScrub;

  /// No description provided for @renderShared.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get renderShared;

  /// No description provided for @renderSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to your device (album \'{album}\')'**
  String renderSaved(String album);

  /// No description provided for @busyTitle.
  ///
  /// In en, this message translates to:
  /// **'Please wait'**
  String get busyTitle;

  /// No description provided for @busyImporting.
  ///
  /// In en, this message translates to:
  /// **'1s Diary is busy importing. Share again when it\'s done.'**
  String get busyImporting;

  /// No description provided for @busyRendering.
  ///
  /// In en, this message translates to:
  /// **'1s Diary is busy rendering. Share again when it\'s done.'**
  String get busyRendering;

  /// No description provided for @receiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Add to diary'**
  String get receiveTitle;

  /// No description provided for @receiveWait.
  ///
  /// In en, this message translates to:
  /// **'Adding the items… please wait'**
  String get receiveWait;

  /// No description provided for @receiveChoose.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Add {count} item for} other{Add {count} items for}}'**
  String receiveChoose(int count);

  /// No description provided for @receiveWhoseDiary.
  ///
  /// In en, this message translates to:
  /// **'Whose diary is this? Add the child first.'**
  String get receiveWhoseDiary;

  /// No description provided for @receiveAdding.
  ///
  /// In en, this message translates to:
  /// **'Adding {done} of {total}…'**
  String receiveAdding(int done, int total);

  /// No description provided for @importNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} item for {name}} other{{count} items for {name}}}'**
  String importNotificationTitle(int count, String name);

  /// No description provided for @importNotificationProgress.
  ///
  /// In en, this message translates to:
  /// **'Adding to the diary…'**
  String get importNotificationProgress;

  /// No description provided for @importNotificationDone.
  ///
  /// In en, this message translates to:
  /// **'Added to the diary'**
  String get importNotificationDone;

  /// No description provided for @importNotificationDoneText.
  ///
  /// In en, this message translates to:
  /// **'Tap to see what was added.'**
  String get importNotificationDoneText;

  /// No description provided for @receiveAddedTo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{count} added to {month}}}'**
  String receiveAddedTo(int count, String month);

  /// No description provided for @receiveReopened.
  ///
  /// In en, this message translates to:
  /// **'{month} was rendered — render it again'**
  String receiveReopened(String month);

  /// No description provided for @receiveSkippedDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{count} skipped: {month} is done}}'**
  String receiveSkippedDone(int count, String month);

  /// No description provided for @receiveSkippedNoDate.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{count} skipped: no capture date}}'**
  String receiveSkippedNoDate(int count);

  /// No description provided for @receiveCouldNotAdd.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} could not be added} other{{count} could not be added}}'**
  String receiveCouldNotAdd(int count);

  /// No description provided for @receiveNothingNew.
  ///
  /// In en, this message translates to:
  /// **'Nothing new: these items are already in the diary.'**
  String get receiveNothingNew;

  /// No description provided for @receiveOpenMonth.
  ///
  /// In en, this message translates to:
  /// **'Open {month}'**
  String receiveOpenMonth(String month);

  /// No description provided for @receiveShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t add the items. Please try again.'**
  String get receiveShareFailed;

  /// No description provided for @receiveLoadChildrenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the children. Please try again.'**
  String get receiveLoadChildrenFailed;

  /// No description provided for @lowStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Low storage'**
  String get lowStorageTitle;

  /// No description provided for @lowStorageMessage.
  ///
  /// In en, this message translates to:
  /// **'There may not be enough space on the device for these items.'**
  String get lowStorageMessage;

  /// No description provided for @lowStorageContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue anyway'**
  String get lowStorageContinue;

  /// No description provided for @failureUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t be read from the app it was shared from'**
  String get failureUnreadable;

  /// No description provided for @failureUnanalyzable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t be analyzed'**
  String get failureUnanalyzable;

  /// No description provided for @failureUnsavable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t be saved on the device'**
  String get failureUnsavable;

  /// No description provided for @failureUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Unsupported file type'**
  String get failureUnsupported;

  /// No description provided for @failureNoCaptureDate.
  ///
  /// In en, this message translates to:
  /// **'No capture date'**
  String get failureNoCaptureDate;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsChildren.
  ///
  /// In en, this message translates to:
  /// **'Children'**
  String get settingsChildren;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System language'**
  String get languageSystem;

  /// Always in German, whatever the app's language.
  ///
  /// In en, this message translates to:
  /// **'Deutsch'**
  String get languageGerman;

  /// Always in English, whatever the app's language.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @settingsShowHintsAgain.
  ///
  /// In en, this message translates to:
  /// **'Show hints again'**
  String get settingsShowHintsAgain;

  /// No description provided for @settingsShowHintsAgainSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The tour and tips show once more'**
  String get settingsShowHintsAgainSubtitle;

  /// No description provided for @settingsStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get settingsStorage;

  /// No description provided for @settingsFeedback.
  ///
  /// In en, this message translates to:
  /// **'Send feedback'**
  String get settingsFeedback;

  /// No description provided for @settingsFeedbackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ideas, problems or questions, by email'**
  String get settingsFeedbackSubtitle;

  /// No description provided for @feedbackEmailSubject.
  ///
  /// In en, this message translates to:
  /// **'Feedback on 1s Diary'**
  String get feedbackEmailSubject;

  /// No description provided for @feedbackEmailBody.
  ///
  /// In en, this message translates to:
  /// **'\n\n\n---\nWrite above the line. These details help with problems; you can delete them:\n{details}'**
  String feedbackEmailBody(String details);

  /// No description provided for @feedbackAndroidVersion.
  ///
  /// In en, this message translates to:
  /// **'Android {release} (API {sdk})'**
  String feedbackAndroidVersion(String release, String sdk);

  /// No description provided for @feedbackNoEmailApp.
  ///
  /// In en, this message translates to:
  /// **'No email app found. Write to {address}.'**
  String feedbackNoEmailApp(String address);

  /// No description provided for @feedbackCopyAddress.
  ///
  /// In en, this message translates to:
  /// **'Copy address'**
  String get feedbackCopyAddress;

  /// No description provided for @storageTotal.
  ///
  /// In en, this message translates to:
  /// **'{size} used on this device'**
  String storageTotal(String size);

  /// No description provided for @storageFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get storageFinish;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About & privacy'**
  String get settingsAbout;

  /// No description provided for @aboutTagline.
  ///
  /// In en, this message translates to:
  /// **'One second a day, one video a month.'**
  String get aboutTagline;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// No description provided for @aboutPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get aboutPrivacyPolicy;

  /// No description provided for @aboutLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get aboutLicenses;

  /// No description provided for @privacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyTitle;

  /// No description provided for @privacyStaysOnPhone.
  ///
  /// In en, this message translates to:
  /// **'Your photos and videos stay on this device.'**
  String get privacyStaysOnPhone;

  /// No description provided for @privacyNothingCollected.
  ///
  /// In en, this message translates to:
  /// **'Nothing is collected, sent or shared, except what you share yourself.'**
  String get privacyNothingCollected;

  /// No description provided for @privacyNoInternet.
  ///
  /// In en, this message translates to:
  /// **'1s Diary has no internet access.'**
  String get privacyNoInternet;

  /// No description provided for @privacyUninstall.
  ///
  /// In en, this message translates to:
  /// **'Uninstalling the app deletes everything it stored. Videos you saved to your gallery or shared stay where you put them.'**
  String get privacyUninstall;

  /// No description provided for @tourSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get tourSkip;

  /// No description provided for @tourNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get tourNext;

  /// No description provided for @tourPage.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {count}'**
  String tourPage(int page, int count);

  /// No description provided for @tourWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to 1s Diary'**
  String get tourWelcomeTitle;

  /// No description provided for @tourWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'One second a day, one video a month – for each of your children.'**
  String get tourWelcomeBody;

  /// No description provided for @tourShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Share photos & videos in'**
  String get tourShareTitle;

  /// No description provided for @tourShareBody.
  ///
  /// In en, this message translates to:
  /// **'In your Gallery, Google Photos or WhatsApp: select items → Share → 1s Diary.'**
  String get tourShareBody;

  /// No description provided for @tourChildTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick the child'**
  String get tourChildTitle;

  /// No description provided for @tourChildBody.
  ///
  /// In en, this message translates to:
  /// **'Every item goes on the day it was taken. You can fix a day in the calendar any time.'**
  String get tourChildBody;

  /// No description provided for @tourAddMyChildren.
  ///
  /// In en, this message translates to:
  /// **'Add my children'**
  String get tourAddMyChildren;

  /// No description provided for @tourLetsGo.
  ///
  /// In en, this message translates to:
  /// **'Let\'s go'**
  String get tourLetsGo;

  /// No description provided for @tipGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get tipGotIt;

  /// No description provided for @tipCalendar.
  ///
  /// In en, this message translates to:
  /// **'Tap a day to choose its second or borrow a clip. The small icon shows video, motion photo or photo; the arrow marks a borrowed clip; +1 counts spares.'**
  String get tipCalendar;

  /// No description provided for @tipDayEditor.
  ///
  /// In en, this message translates to:
  /// **'Drag the yellow box to pick the second. Swipe to go to the next day. Orange shows how loud it is.'**
  String get tipDayEditor;

  /// No description provided for @tipReceive.
  ///
  /// In en, this message translates to:
  /// **'Pick the child these items are for.'**
  String get tipReceive;

  /// No description provided for @tipUncertainDate.
  ///
  /// In en, this message translates to:
  /// **'This date is a guess, e.g. from WhatsApp. Tap it to confirm or change it.'**
  String get tipUncertainDate;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
