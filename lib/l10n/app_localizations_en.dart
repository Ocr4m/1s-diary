// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => '1s Diary';

  @override
  String get homeTitleAfterMark => 'Diary';

  @override
  String get homeNewMonth => 'New month';

  @override
  String get homeLoadError => 'Couldn\'t load your months.';

  @override
  String get homeAskForChildTitle => 'Who is the diary for?';

  @override
  String get homeAskForChildMessage => 'Add a child to start their one-second-a-day diary.';

  @override
  String get homeAddChild => 'Add a child';

  @override
  String get homeFirstMonthTitle => 'Start your first month';

  @override
  String get homeFirstMonthHint =>
      'Select photos and videos in your Gallery, Google Photos or WhatsApp and share them to 1s Diary.';

  @override
  String get homeMonthOptionsTooltip => 'Month options';

  @override
  String get homeRemoveMonth => 'Remove month';

  @override
  String homeMonthRemoved(String month) {
    return '$month removed';
  }

  @override
  String get homeMenuTooltip => 'More';

  @override
  String get pillDone => 'Done';

  @override
  String get pillShared => 'Shared ✓';

  @override
  String get pillSharedSpoken => 'Shared';

  @override
  String homeFilledCountSemantics(int filled, int total) {
    return '$filled of $total days filled';
  }

  @override
  String get pillRendered => 'Rendered';

  @override
  String get pillReadyToRender => 'Ready to render';

  @override
  String pillDaysOpen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days open',
      one: '$count day open',
    );
    return '$_temp0';
  }

  @override
  String get pillAllFilled => 'All filled';

  @override
  String homeFinish(String size) {
    return 'Finish · frees $size';
  }

  @override
  String homeFreesTotal(String total) {
    return 'frees $total';
  }

  @override
  String get commonCancel => 'Cancel';

  @override
  String get newMonthDialogMessage =>
      'Every child gets this month. You add their photos and videos next.';

  @override
  String newMonthStarted(String month) {
    return '$month · started';
  }

  @override
  String get newMonthStart => 'Start month';

  @override
  String get actionFailed => 'That didn\'t work. Please try again.';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonDone => 'Done';

  @override
  String get commonSave => 'Save';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonDiscard => 'Discard';

  @override
  String get commonUndo => 'Undo';

  @override
  String get commonOk => 'OK';

  @override
  String get commonName => 'Name';

  @override
  String get statusDraft => 'Draft';

  @override
  String get statusRendered => 'Rendered';

  @override
  String get statusExported => 'Exported';

  @override
  String get statusDone => 'Done';

  @override
  String get kindVideo => 'Video';

  @override
  String get kindMotionPhoto => 'Motion photo';

  @override
  String get kindPhoto => 'Photo';

  @override
  String get dayStatusVideo => 'video';

  @override
  String get dayStatusMotionPhoto => 'motion photo';

  @override
  String get dayStatusPhoto => 'photo';

  @override
  String get dayStatusBorrowed => 'borrowed';

  @override
  String get dayStatusEmpty => 'empty';

  @override
  String daySemantics(int day, String status, int spares) {
    String _temp0 = intl.Intl.pluralLogic(
      spares,
      locale: localeName,
      other: ', $spares spare',
      zero: '',
    );
    return '$day, $status$_temp0';
  }

  @override
  String get monthTitleFallback => 'Month';

  @override
  String get monthLoadError => 'Couldn\'t load this month.';

  @override
  String get monthActionsTooltip => 'Month actions';

  @override
  String get monthAddMore => 'Add more items';

  @override
  String get monthMarkDone => 'Mark done';

  @override
  String get monthDoneTitle => 'This month is done';

  @override
  String get monthDoneEmptyMessage => 'It has no photos or videos.';

  @override
  String get monthEmptyTitle => 'No photos or videos yet';

  @override
  String get monthEmptyMessage =>
      'Share this month\'s photos and videos from your Gallery, Google Photos or WhatsApp.';

  @override
  String get monthAddPhotos => 'Add photos & videos';

  @override
  String monthAddPhotosFor(String name) {
    return 'Add photos & videos for $name';
  }

  @override
  String monthFilled(int filled, int total) {
    return '$filled/$total filled';
  }

  @override
  String get monthPreviewVideo => 'Preview video';

  @override
  String get monthCreateVideo => 'Create video';

  @override
  String get monthWatchVideo => 'Watch video';

  @override
  String get monthAllDaysFilled => 'All days filled';

  @override
  String monthDaysOpenLine(int open, int toCome) {
    String _temp0 = intl.Intl.pluralLogic(
      open,
      locale: localeName,
      other: '$open days still open',
      one: '$open day still open',
      zero: 'Nothing open',
    );
    String _temp1 = intl.Intl.pluralLogic(
      toCome,
      locale: localeName,
      other: ' · $toCome to come',
      zero: '',
    );
    return '$_temp0$_temp1';
  }

  @override
  String get dayPhaseOpen => 'open';

  @override
  String get dayPhaseLeftEmpty => 'left empty';

  @override
  String get dayPhaseToCome => 'to come';

  @override
  String daySemanticsToday(String label) {
    return '$label, today';
  }

  @override
  String monthMarkDoneTitle(String month) {
    return 'Mark $month as done?';
  }

  @override
  String monthMarkDoneMessage(String storage) {
    return 'This frees $storage on this device by deleting the month\'s downloaded photos and videos. The month can\'t be edited afterwards.';
  }

  @override
  String monthMarkDoneWithVideoMessage(String storage) {
    return 'This frees $storage on this device by deleting the month\'s downloaded photos and videos and its rendered video. The month can\'t be edited afterwards.';
  }

  @override
  String get monthVideoNotExported =>
      'Its video has not been exported yet: use \"Save to device\" first to keep it.';

  @override
  String get monthVideoNotRendered => 'Its video has not been rendered yet.';

  @override
  String monthDiscarded(String month) {
    return '$month discarded';
  }

  @override
  String monthDiscardTitle(String month) {
    return 'Discard $month?';
  }

  @override
  String monthDiscardMessage(String storage) {
    return 'This deletes the month\'s plan and its downloaded files ($storage). The originals in your other apps stay untouched.';
  }

  @override
  String borrowTitle(String day) {
    return 'Borrow for $day';
  }

  @override
  String get borrowNone => 'There are no items from other days.';

  @override
  String get borrowNearest => 'Nearest days first.';

  @override
  String borrowUsedOn(String day) {
    return 'used on $day';
  }

  @override
  String borrowDaysAway(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days away',
      one: '1 day away',
    );
    return '$_temp0';
  }

  @override
  String get childrenTitle => 'Children';

  @override
  String get childrenEmptyTitle => 'No children yet';

  @override
  String get childrenEmptyMessage => 'Add a child to start their diary.';

  @override
  String get childrenLoadError => 'Couldn\'t load the children.';

  @override
  String get childrenAdd => 'Add child';

  @override
  String get childrenRename => 'Rename child';

  @override
  String get shareHint =>
      'Select items in your Gallery, Google Photos or WhatsApp and share them to 1s Diary.';

  @override
  String get openGooglePhotos => 'Open Google Photos';

  @override
  String get googlePhotosMissing => 'Google Photos isn\'t installed.';

  @override
  String get dayEmpty => 'No photo or video this day – borrow one';

  @override
  String get dayEmptyDone => 'No photo or video this day';

  @override
  String get dayLoadError => 'Couldn\'t load this day.';

  @override
  String get dayMonthDoneSnack => 'This month is done and can no longer be changed';

  @override
  String get daySaveFailed => 'Couldn\'t save';

  @override
  String get dayDiscardChangeTitle => 'Discard unsaved change?';

  @override
  String get dayDiscardChangeMessage => 'The last change couldn\'t be saved.';

  @override
  String get dayStay => 'Stay';

  @override
  String get dayStaysEmpty => 'It stays empty until you choose an item.';

  @override
  String get dayBorrow => 'Borrow…';

  @override
  String dayBorrowedFrom(String day) {
    return 'borrowed from $day';
  }

  @override
  String get dayChosenSecond => 'Chosen second';

  @override
  String get dayCropPosition => 'Crop position';

  @override
  String get dayDragToFrame => 'Drag to frame';

  @override
  String dayBarPrevious(String day) {
    return 'Previous day: $day';
  }

  @override
  String dayBarNext(String day) {
    return 'Next day: $day';
  }

  @override
  String get dayOtherItems => 'Clips from this day';

  @override
  String get dayNoOtherItems => 'Nothing else was captured on this day.';

  @override
  String get dayChosenForThisDay => 'In the video';

  @override
  String get dayNotUsed => 'Not used';

  @override
  String get daySendToEmptyDay => 'Send to empty day';

  @override
  String dayAlreadyUsedOn(String day) {
    return 'Already used on $day';
  }

  @override
  String get dayClear => 'Clear day';

  @override
  String get dayCleared => 'Day cleared';

  @override
  String get dayDoneNote => 'Its days can no longer be changed.';

  @override
  String get daySendDialogTitle => 'Send to an empty day';

  @override
  String get dateUncertain => 'Date uncertain';

  @override
  String daySemanticsDateUncertain(String label) {
    return '$label, date uncertain';
  }

  @override
  String get dayDateUncertainExplanation =>
      'This date may be the day the file was sent or saved, not the day it was taken.';

  @override
  String get dayDateIsRight => 'Date is right';

  @override
  String get dayChangeDate => 'Change date…';

  @override
  String get dayPickDateHelp => 'When was this taken?';

  @override
  String dayMovedTo(String day) {
    return 'Moved to $day';
  }

  @override
  String get dayMoveTargetDone => 'That month is done, so nothing can be moved into it.';

  @override
  String get dayDateChangeFailed => 'Couldn\'t change the date. Please try again.';

  @override
  String get dayItemMenu => 'More options';

  @override
  String get dayRemoveItem => 'Remove';

  @override
  String get dayRemoved => 'Removed';

  @override
  String get dayRemoveFailed => 'Couldn\'t remove it. Please try again.';

  @override
  String get renderTitle => 'Render';

  @override
  String get renderAgain => 'Render again';

  @override
  String get renderWait => 'Rendering… please wait';

  @override
  String get renderDoneMessage =>
      'Its downloaded files were removed, so it can no longer be rendered.';

  @override
  String get renderRendering => 'Rendering the video…';

  @override
  String get otherAppsMeanwhile => 'You can use other apps meanwhile.';

  @override
  String get workProgressChannel => 'In progress';

  @override
  String get workResultChannel => 'Finished';

  @override
  String get renderNotificationDone => 'Tap to watch it.';

  @override
  String get renderNotificationFailed => 'The video couldn\'t be made. Open 1s Diary to try again.';

  @override
  String get renderOldVideoKept => 'Your previous video is still there.';

  @override
  String get renderWatchOldVideo => 'Watch previous video';

  @override
  String get renderBackToEdit => 'Back to edit';

  @override
  String get renderShare => 'Share…';

  @override
  String get renderSaveToPhone => 'Save to device';

  @override
  String get renderPreviewFailed =>
      'The preview cannot be played, but the video can still be shared.';

  @override
  String get renderMonthGone => 'This month no longer exists.';

  @override
  String get renderNothing => 'Nothing to render yet: no day of this month has a clip or photo.';

  @override
  String get renderFailed => 'Rendering failed. Try again.';

  @override
  String get renderNoRoom => 'Couldn\'t make room for the video. Free some space and try again.';

  @override
  String get renderUnrenderable =>
      'This month can\'t be rendered: a video file is missing. Share the month\'s videos again.';

  @override
  String get renderShareFailed => 'Couldn\'t open the share sheet. Please try again.';

  @override
  String get renderSaveFailed =>
      'Couldn\'t save the video. Check that 1s Diary may access photos and videos, then try again.';

  @override
  String renderSharedOn(String date) {
    return 'Shared on $date';
  }

  @override
  String renderSavedOn(String date) {
    return 'Saved on $date';
  }

  @override
  String get renderSharedNoDate => 'Shared ✓';

  @override
  String renderFinish(String month, String size) {
    return 'Finish $month · frees $size';
  }

  @override
  String renderReady(String month) {
    return '$month is ready 🎉';
  }

  @override
  String get renderPreviewReady => 'Preview is ready 🎉';

  @override
  String get renderPause => 'Pause';

  @override
  String get renderPlay => 'Play';

  @override
  String get renderMute => 'Mute';

  @override
  String get renderUnmute => 'Unmute';

  @override
  String get renderScrub => 'Position in the video';

  @override
  String get renderShared => 'Shared';

  @override
  String renderSaved(String album) {
    return 'Saved to your device (album \'$album\')';
  }

  @override
  String get busyTitle => 'Please wait';

  @override
  String get busyImporting => '1s Diary is busy importing. Share again when it\'s done.';

  @override
  String get busyRendering => '1s Diary is busy rendering. Share again when it\'s done.';

  @override
  String get receiveTitle => 'Add to diary';

  @override
  String get receiveWait => 'Adding the items… please wait';

  @override
  String receiveChoose(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count items for',
      one: 'Add $count item for',
    );
    return '$_temp0';
  }

  @override
  String get receiveWhoseDiary => 'Whose diary is this? Add the child first.';

  @override
  String receiveAdding(int done, int total) {
    return 'Adding $done of $total…';
  }

  @override
  String importNotificationTitle(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items for $name',
      one: '$count item for $name',
    );
    return '$_temp0';
  }

  @override
  String get importNotificationProgress => 'Adding to the diary…';

  @override
  String get importNotificationDone => 'Added to the diary';

  @override
  String get importNotificationDoneText => 'Tap to see what was added.';

  @override
  String receiveAddedTo(int count, String month) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count added to $month',
    );
    return '$_temp0';
  }

  @override
  String receiveReopened(String month) {
    return '$month was rendered — render it again';
  }

  @override
  String receiveSkippedDone(int count, String month) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count skipped: $month is done',
    );
    return '$_temp0';
  }

  @override
  String receiveSkippedNoDate(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count skipped: no capture date',
    );
    return '$_temp0';
  }

  @override
  String receiveCouldNotAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count could not be added',
      one: '$count could not be added',
    );
    return '$_temp0';
  }

  @override
  String get receiveNothingNew => 'Nothing new: these items are already in the diary.';

  @override
  String receiveOpenMonth(String month) {
    return 'Open $month';
  }

  @override
  String get receiveShareFailed => 'Couldn\'t add the items. Please try again.';

  @override
  String get receiveLoadChildrenFailed => 'Couldn\'t load the children. Please try again.';

  @override
  String get lowStorageTitle => 'Low storage';

  @override
  String get lowStorageMessage => 'There may not be enough space on the device for these items.';

  @override
  String get lowStorageContinue => 'Continue anyway';

  @override
  String get failureUnreadable => 'Couldn\'t be read from the app it was shared from';

  @override
  String get failureUnanalyzable => 'Couldn\'t be analyzed';

  @override
  String get failureUnsavable => 'Couldn\'t be saved on the device';

  @override
  String get failureUnsupported => 'Unsupported file type';

  @override
  String get failureNoCaptureDate => 'No capture date';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsChildren => 'Children';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get languageSystem => 'System language';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsShowHintsAgain => 'Show hints again';

  @override
  String get settingsShowHintsAgainSubtitle => 'The tour and tips show once more';

  @override
  String get settingsStorage => 'Storage';

  @override
  String get settingsFeedback => 'Send feedback';

  @override
  String get settingsFeedbackSubtitle => 'Ideas, problems or questions, by email';

  @override
  String get feedbackEmailSubject => 'Feedback on 1s Diary';

  @override
  String feedbackEmailBody(String details) {
    return '\n\n\n---\nWrite above the line. These details help with problems; you can delete them:\n$details';
  }

  @override
  String feedbackAndroidVersion(String release, String sdk) {
    return 'Android $release (API $sdk)';
  }

  @override
  String feedbackNoEmailApp(String address) {
    return 'No email app found. Write to $address.';
  }

  @override
  String get feedbackCopyAddress => 'Copy address';

  @override
  String storageTotal(String size) {
    return '$size used on this device';
  }

  @override
  String get storageFinish => 'Finish';

  @override
  String get settingsAbout => 'About & privacy';

  @override
  String get aboutTagline => 'One second a day, one video a month.';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutPrivacyPolicy => 'Privacy policy';

  @override
  String get aboutLicenses => 'Open-source licenses';

  @override
  String get privacyTitle => 'Privacy policy';

  @override
  String get privacyStaysOnPhone => 'Your photos and videos stay on this device.';

  @override
  String get privacyNothingCollected =>
      'Nothing is collected, sent or shared, except what you share yourself.';

  @override
  String get privacyNoInternet => '1s Diary has no internet access.';

  @override
  String get privacyUninstall =>
      'Uninstalling the app deletes everything it stored. Videos you saved to your gallery or shared stay where you put them.';

  @override
  String get tourSkip => 'Skip';

  @override
  String get tourNext => 'Next';

  @override
  String tourPage(int page, int count) {
    return 'Page $page of $count';
  }

  @override
  String get tourWelcomeTitle => 'Welcome to 1s Diary';

  @override
  String get tourWelcomeBody => 'One second a day, one video a month – for each of your children.';

  @override
  String get tourShareTitle => 'Share photos & videos in';

  @override
  String get tourShareBody =>
      'In your Gallery, Google Photos or WhatsApp: select items → Share → 1s Diary.';

  @override
  String get tourChildTitle => 'Pick the child';

  @override
  String get tourChildBody =>
      'Every item goes on the day it was taken. You can fix a day in the calendar any time.';

  @override
  String get tourAddMyChildren => 'Add my children';

  @override
  String get tourLetsGo => 'Let\'s go';

  @override
  String get tipGotIt => 'Got it';

  @override
  String get tipCalendar =>
      'Tap a day to choose its second or borrow a clip. The small icon shows video, motion photo or photo; the arrow marks a borrowed clip; +1 counts spares.';

  @override
  String get tipDayEditor =>
      'Drag the yellow box to pick the second. Swipe to go to the next day. Orange shows how loud it is.';

  @override
  String get tipReceive => 'Pick the child these items are for.';

  @override
  String get tipUncertainDate =>
      'This date is a guess, e.g. from WhatsApp. Tap it to confirm or change it.';
}
