// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => '1s Diary';

  @override
  String get homeTitleAfterMark => 'Diary';

  @override
  String get homeNewMonth => 'Neuer Monat';

  @override
  String get homeLoadError => 'Deine Monate konnten nicht geladen werden.';

  @override
  String get homeAskForChildTitle => 'Für wen ist das Tagebuch?';

  @override
  String get homeAskForChildMessage =>
      'Füge ein Kind hinzu, um sein Ein-Sekunden-pro-Tag-Tagebuch zu starten.';

  @override
  String get homeAddChild => 'Kind hinzufügen';

  @override
  String get homeFirstMonthTitle => 'Starte deinen ersten Monat';

  @override
  String get homeFirstMonthHint =>
      'Wähle in deiner Galerie, Google Fotos oder WhatsApp Fotos und Videos aus und teile sie mit 1s Diary.';

  @override
  String get homeMonthOptionsTooltip => 'Monatsoptionen';

  @override
  String get homeRemoveMonth => 'Monat entfernen';

  @override
  String homeMonthRemoved(String month) {
    return '$month entfernt';
  }

  @override
  String get homeMenuTooltip => 'Mehr';

  @override
  String get pillDone => 'Erledigt';

  @override
  String get pillShared => 'Geteilt ✓';

  @override
  String get pillSharedSpoken => 'Geteilt';

  @override
  String homeFilledCountSemantics(int filled, int total) {
    return '$filled von $total Tagen gefüllt';
  }

  @override
  String get pillRendered => 'Erstellt';

  @override
  String get pillReadyToRender => 'Bereit zum Erstellen';

  @override
  String pillDaysOpen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tage offen',
      one: '$count Tag offen',
    );
    return '$_temp0';
  }

  @override
  String get pillAllFilled => 'Alles gefüllt';

  @override
  String homeFinish(String size) {
    return 'Abschließen · gibt $size frei';
  }

  @override
  String homeFreesTotal(String total) {
    return 'gibt $total frei';
  }

  @override
  String get commonCancel => 'Abbrechen';

  @override
  String get newMonthDialogMessage =>
      'Jedes Kind bekommt diesen Monat. Als Nächstes fügst du die Fotos und Videos hinzu.';

  @override
  String newMonthStarted(String month) {
    return '$month · begonnen';
  }

  @override
  String get newMonthStart => 'Monat starten';

  @override
  String get actionFailed => 'Das hat nicht geklappt. Bitte versuche es noch einmal.';

  @override
  String get commonRetry => 'Erneut versuchen';

  @override
  String get commonDone => 'Fertig';

  @override
  String get commonSave => 'Speichern';

  @override
  String get commonAdd => 'Hinzufügen';

  @override
  String get commonDiscard => 'Verwerfen';

  @override
  String get commonUndo => 'Rückgängig';

  @override
  String get commonOk => 'OK';

  @override
  String get commonName => 'Name';

  @override
  String get statusDraft => 'Entwurf';

  @override
  String get statusRendered => 'Video erstellt';

  @override
  String get statusExported => 'Exportiert';

  @override
  String get statusDone => 'Erledigt';

  @override
  String get kindVideo => 'Video';

  @override
  String get kindMotionPhoto => 'Bewegtes Foto';

  @override
  String get kindPhoto => 'Foto';

  @override
  String get dayStatusVideo => 'Video';

  @override
  String get dayStatusMotionPhoto => 'Bewegtes Foto';

  @override
  String get dayStatusPhoto => 'Foto';

  @override
  String get dayStatusBorrowed => 'ausgeliehen';

  @override
  String get dayStatusEmpty => 'leer';

  @override
  String daySemantics(int day, String status, int spares) {
    String _temp0 = intl.Intl.pluralLogic(
      spares,
      locale: localeName,
      other: ', $spares Reserven',
      one: ', $spares Reserve',
      zero: '',
    );
    return '$day, $status$_temp0';
  }

  @override
  String get monthTitleFallback => 'Monat';

  @override
  String get monthLoadError => 'Dieser Monat konnte nicht geladen werden.';

  @override
  String get monthActionsTooltip => 'Monatsaktionen';

  @override
  String get monthAddMore => 'Mehr hinzufügen';

  @override
  String get monthMarkDone => 'Als erledigt markieren';

  @override
  String get monthDoneTitle => 'Dieser Monat ist erledigt';

  @override
  String get monthDoneEmptyMessage => 'Er hat keine Fotos oder Videos.';

  @override
  String get monthEmptyTitle => 'Noch keine Fotos oder Videos';

  @override
  String get monthEmptyMessage =>
      'Teile die Fotos und Videos dieses Monats aus deiner Galerie, Google Fotos oder WhatsApp.';

  @override
  String get monthAddPhotos => 'Fotos & Videos hinzufügen';

  @override
  String monthAddPhotosFor(String name) {
    return 'Fotos & Videos für $name hinzufügen';
  }

  @override
  String monthFilled(int filled, int total) {
    return '$filled/$total gefüllt';
  }

  @override
  String get monthPreviewVideo => 'Video ansehen (Vorschau)';

  @override
  String get monthCreateVideo => 'Video erstellen';

  @override
  String get monthWatchVideo => 'Video ansehen';

  @override
  String get monthAllDaysFilled => 'Alle Tage gefüllt';

  @override
  String monthDaysOpenLine(int open, int toCome) {
    String _temp0 = intl.Intl.pluralLogic(
      open,
      locale: localeName,
      other: '$open Tage noch offen',
      one: '$open Tag noch offen',
      zero: 'Nichts offen',
    );
    String _temp1 = intl.Intl.pluralLogic(
      toCome,
      locale: localeName,
      other: ' · $toCome kommen noch',
      zero: '',
    );
    return '$_temp0$_temp1';
  }

  @override
  String get dayPhaseOpen => 'offen';

  @override
  String get dayPhaseLeftEmpty => 'leer gelassen';

  @override
  String get dayPhaseToCome => 'kommt noch';

  @override
  String daySemanticsToday(String label) {
    return '$label, heute';
  }

  @override
  String monthMarkDoneTitle(String month) {
    return '$month als erledigt markieren?';
  }

  @override
  String monthMarkDoneMessage(String storage) {
    return 'Das gibt $storage auf diesem Gerät frei, weil die heruntergeladenen Fotos und Videos des Monats gelöscht werden. Danach lässt sich der Monat nicht mehr bearbeiten.';
  }

  @override
  String monthMarkDoneWithVideoMessage(String storage) {
    return 'Das gibt $storage auf diesem Gerät frei, weil die heruntergeladenen Fotos und Videos des Monats und sein erstelltes Video gelöscht werden. Danach lässt sich der Monat nicht mehr bearbeiten.';
  }

  @override
  String get monthVideoNotExported =>
      'Sein Video wurde noch nicht exportiert: Nutze zuerst „Auf dem Gerät speichern“, um es zu behalten.';

  @override
  String get monthVideoNotRendered => 'Sein Video wurde noch nicht erstellt.';

  @override
  String monthDiscarded(String month) {
    return '$month verworfen';
  }

  @override
  String monthDiscardTitle(String month) {
    return '$month verwerfen?';
  }

  @override
  String monthDiscardMessage(String storage) {
    return 'Das löscht den Plan des Monats und seine heruntergeladenen Dateien ($storage). Die Originale in deinen anderen Apps bleiben unangetastet.';
  }

  @override
  String borrowTitle(String day) {
    return 'Für $day ausleihen';
  }

  @override
  String get borrowNone => 'Es gibt keine Aufnahmen von anderen Tagen.';

  @override
  String get borrowNearest => 'Die nächsten Tage zuerst.';

  @override
  String borrowUsedOn(String day) {
    return 'verwendet am $day';
  }

  @override
  String borrowDaysAway(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days Tage entfernt',
      one: '1 Tag entfernt',
    );
    return '$_temp0';
  }

  @override
  String get childrenTitle => 'Kinder';

  @override
  String get childrenEmptyTitle => 'Noch keine Kinder';

  @override
  String get childrenEmptyMessage => 'Füge ein Kind hinzu, um sein Tagebuch zu starten.';

  @override
  String get childrenLoadError => 'Die Kinder konnten nicht geladen werden.';

  @override
  String get childrenAdd => 'Kind hinzufügen';

  @override
  String get childrenRename => 'Kind umbenennen';

  @override
  String get shareHint =>
      'Wähle in deiner Galerie, Google Fotos oder WhatsApp Fotos und Videos aus und teile sie mit 1s Diary.';

  @override
  String get openGooglePhotos => 'Google Fotos öffnen';

  @override
  String get googlePhotosMissing => 'Google Fotos ist nicht installiert.';

  @override
  String get dayEmpty => 'Kein Foto oder Video an diesem Tag – leih dir eines aus';

  @override
  String get dayEmptyDone => 'Kein Foto oder Video an diesem Tag';

  @override
  String get dayLoadError => 'Dieser Tag konnte nicht geladen werden.';

  @override
  String get dayMonthDoneSnack => 'Dieser Monat ist erledigt und kann nicht mehr geändert werden';

  @override
  String get daySaveFailed => 'Speichern hat nicht geklappt';

  @override
  String get dayDiscardChangeTitle => 'Nicht gespeicherte Änderung verwerfen?';

  @override
  String get dayDiscardChangeMessage => 'Die letzte Änderung konnte nicht gespeichert werden.';

  @override
  String get dayStay => 'Bleiben';

  @override
  String get dayStaysEmpty => 'Er bleibt leer, bis du etwas auswählst.';

  @override
  String get dayBorrow => 'Ausleihen…';

  @override
  String dayBorrowedFrom(String day) {
    return 'ausgeliehen von $day';
  }

  @override
  String get dayChosenSecond => 'Gewählte Sekunde';

  @override
  String get dayCropPosition => 'Bildausschnitt';

  @override
  String get dayDragToFrame => 'Zum Ausrichten ziehen';

  @override
  String dayBarPrevious(String day) {
    return 'Vorheriger Tag: $day';
  }

  @override
  String dayBarNext(String day) {
    return 'Nächster Tag: $day';
  }

  @override
  String get dayOtherItems => 'Aufnahmen von diesem Tag';

  @override
  String get dayNoOtherItems => 'An diesem Tag wurde nichts weiter aufgenommen.';

  @override
  String get dayChosenForThisDay => 'Im Video';

  @override
  String get dayNotUsed => 'Nicht verwendet';

  @override
  String get daySendToEmptyDay => 'An leeren Tag senden';

  @override
  String dayAlreadyUsedOn(String day) {
    return 'Schon verwendet am $day';
  }

  @override
  String get dayClear => 'Tag leeren';

  @override
  String get dayCleared => 'Tag geleert';

  @override
  String get dayDoneNote => 'Seine Tage können nicht mehr geändert werden.';

  @override
  String get daySendDialogTitle => 'An einen leeren Tag senden';

  @override
  String get dateUncertain => 'Datum unsicher';

  @override
  String daySemanticsDateUncertain(String label) {
    return '$label, Datum unsicher';
  }

  @override
  String get dayDateUncertainExplanation =>
      'Dieses Datum ist vielleicht der Tag, an dem die Datei verschickt oder gespeichert wurde, nicht der Aufnahmetag.';

  @override
  String get dayDateIsRight => 'Datum stimmt';

  @override
  String get dayChangeDate => 'Datum ändern…';

  @override
  String get dayPickDateHelp => 'Wann wurde das aufgenommen?';

  @override
  String dayMovedTo(String day) {
    return 'Verschoben auf $day';
  }

  @override
  String get dayMoveTargetDone =>
      'Dieser Monat ist erledigt, dahin kann nichts mehr verschoben werden.';

  @override
  String get dayDateChangeFailed =>
      'Das Datum konnte nicht geändert werden. Bitte versuch es noch einmal.';

  @override
  String get dayItemMenu => 'Weitere Optionen';

  @override
  String get dayRemoveItem => 'Entfernen';

  @override
  String get dayRemoved => 'Entfernt';

  @override
  String get dayRemoveFailed => 'Das konnte nicht entfernt werden. Bitte versuch es noch einmal.';

  @override
  String get renderTitle => 'Video erstellen';

  @override
  String get renderAgain => 'Neu erstellen';

  @override
  String get renderWait => 'Das Video wird erstellt… bitte warte';

  @override
  String get renderDoneMessage =>
      'Seine heruntergeladenen Dateien wurden entfernt, deshalb lässt sich kein Video mehr erstellen.';

  @override
  String get renderRendering => 'Das Video wird erstellt…';

  @override
  String get otherAppsMeanwhile => 'Du kannst inzwischen andere Apps nutzen.';

  @override
  String get workProgressChannel => 'Läuft gerade';

  @override
  String get workResultChannel => 'Fertig';

  @override
  String get renderNotificationDone => 'Tippe, um es anzusehen.';

  @override
  String get renderNotificationFailed =>
      'Das Video konnte nicht erstellt werden. Öffne 1s Diary, um es noch einmal zu versuchen.';

  @override
  String get renderOldVideoKept => 'Dein bisheriges Video ist noch da.';

  @override
  String get renderWatchOldVideo => 'Bisheriges Video ansehen';

  @override
  String get renderBackToEdit => 'Zurück zum Bearbeiten';

  @override
  String get renderShare => 'Teilen…';

  @override
  String get renderSaveToPhone => 'Auf dem Gerät speichern';

  @override
  String get renderPreviewFailed =>
      'Die Vorschau lässt sich nicht abspielen, aber das Video kann trotzdem geteilt werden.';

  @override
  String get renderMonthGone => 'Diesen Monat gibt es nicht mehr.';

  @override
  String get renderNothing =>
      'Noch nichts zu erstellen: Kein Tag dieses Monats hat einen Clip oder ein Foto.';

  @override
  String get renderFailed => 'Das Video konnte nicht erstellt werden. Versuche es noch einmal.';

  @override
  String get renderNoRoom =>
      'Für das Video war nicht genug Platz. Schaffe Speicherplatz und versuche es noch einmal.';

  @override
  String get renderUnrenderable =>
      'Aus diesem Monat lässt sich kein Video erstellen: Eine Videodatei fehlt. Teile die Videos des Monats noch einmal.';

  @override
  String get renderShareFailed =>
      'Das Teilen-Menü konnte nicht geöffnet werden. Bitte versuche es noch einmal.';

  @override
  String get renderSaveFailed =>
      'Das Video konnte nicht gespeichert werden. Prüfe, ob 1s Diary auf Fotos und Videos zugreifen darf, und versuche es dann noch einmal.';

  @override
  String renderSharedOn(String date) {
    return 'Geteilt am $date';
  }

  @override
  String renderSavedOn(String date) {
    return 'Gespeichert am $date';
  }

  @override
  String get renderSharedNoDate => 'Geteilt ✓';

  @override
  String renderFinish(String month, String size) {
    return '$month abschließen · gibt $size frei';
  }

  @override
  String renderReady(String month) {
    return '$month ist fertig 🎉';
  }

  @override
  String get renderPreviewReady => 'Vorschau ist fertig 🎉';

  @override
  String get renderPause => 'Pausieren';

  @override
  String get renderPlay => 'Abspielen';

  @override
  String get renderMute => 'Ton aus';

  @override
  String get renderUnmute => 'Ton an';

  @override
  String get renderScrub => 'Position im Video';

  @override
  String get renderShared => 'Geteilt';

  @override
  String renderSaved(String album) {
    return 'Auf dem Gerät gespeichert (Album „$album“)';
  }

  @override
  String get busyTitle => 'Bitte warte einen Moment';

  @override
  String get busyImporting =>
      '1s Diary ist gerade beim Importieren. Teile noch einmal, wenn es fertig ist.';

  @override
  String get busyRendering =>
      '1s Diary erstellt gerade ein Video. Teile noch einmal, wenn es fertig ist.';

  @override
  String get receiveTitle => 'Zum Tagebuch hinzufügen';

  @override
  String get receiveWait => 'Die Dateien werden hinzugefügt… bitte warte';

  @override
  String receiveChoose(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Für wen sind diese $count Dateien?',
      one: 'Für wen ist diese Datei?',
    );
    return '$_temp0';
  }

  @override
  String get receiveWhoseDiary => 'Wessen Tagebuch ist das? Füge zuerst das Kind hinzu.';

  @override
  String receiveAdding(int done, int total) {
    return 'Füge $done von $total hinzu…';
  }

  @override
  String importNotificationTitle(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dateien für $name',
      one: '$count Datei für $name',
    );
    return '$_temp0';
  }

  @override
  String get importNotificationProgress => 'Wird zum Tagebuch hinzugefügt…';

  @override
  String get importNotificationDone => 'Zum Tagebuch hinzugefügt';

  @override
  String get importNotificationDoneText => 'Tippe, um zu sehen, was dazugekommen ist.';

  @override
  String receiveAddedTo(int count, String month) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hinzugefügt zu $month',
    );
    return '$_temp0';
  }

  @override
  String receiveReopened(String month) {
    return 'Für $month gab es schon ein Video – erstelle es neu';
  }

  @override
  String receiveSkippedDone(int count, String month) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count übersprungen: $month ist erledigt',
    );
    return '$_temp0';
  }

  @override
  String receiveSkippedNoDate(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count übersprungen: kein Aufnahmedatum',
    );
    return '$_temp0';
  }

  @override
  String receiveCouldNotAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count konnten nicht hinzugefügt werden',
      one: '$count konnte nicht hinzugefügt werden',
    );
    return '$_temp0';
  }

  @override
  String get receiveNothingNew => 'Nichts Neues: Diese Dateien sind schon im Tagebuch.';

  @override
  String receiveOpenMonth(String month) {
    return '$month öffnen';
  }

  @override
  String get receiveShareFailed =>
      'Die Dateien konnten nicht hinzugefügt werden. Bitte versuche es noch einmal.';

  @override
  String get receiveLoadChildrenFailed =>
      'Die Kinder konnten nicht geladen werden. Bitte versuche es noch einmal.';

  @override
  String get lowStorageTitle => 'Wenig Speicherplatz';

  @override
  String get lowStorageMessage =>
      'Auf dem Gerät ist vielleicht nicht genug Platz für diese Dateien.';

  @override
  String get lowStorageContinue => 'Trotzdem fortfahren';

  @override
  String get failureUnreadable => 'Konnte aus der teilenden App nicht gelesen werden';

  @override
  String get failureUnanalyzable => 'Konnte nicht analysiert werden';

  @override
  String get failureUnsavable => 'Konnte nicht auf dem Gerät gespeichert werden';

  @override
  String get failureUnsupported => 'Dateityp wird nicht unterstützt';

  @override
  String get failureNoCaptureDate => 'Kein Aufnahmedatum';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingsChildren => 'Kinder';

  @override
  String get settingsLanguage => 'Sprache';

  @override
  String get languageSystem => 'Systemsprache';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsShowHintsAgain => 'Tipps wieder zeigen';

  @override
  String get settingsShowHintsAgainSubtitle => 'Tour und Tipps erscheinen noch einmal';

  @override
  String get settingsStorage => 'Speicher';

  @override
  String get settingsFeedback => 'Feedback senden';

  @override
  String get settingsFeedbackSubtitle => 'Ideen, Probleme oder Fragen, per E-Mail';

  @override
  String get feedbackEmailSubject => 'Feedback zu 1s Diary';

  @override
  String feedbackEmailBody(String details) {
    return '\n\n\n---\nSchreib über die Linie. Diese Angaben helfen bei Problemen; du kannst sie löschen:\n$details';
  }

  @override
  String feedbackAndroidVersion(String release, String sdk) {
    return 'Android $release (API $sdk)';
  }

  @override
  String feedbackNoEmailApp(String address) {
    return 'Keine E-Mail-App gefunden. Schreib an $address.';
  }

  @override
  String get feedbackCopyAddress => 'Adresse kopieren';

  @override
  String storageTotal(String size) {
    return '$size auf diesem Gerät belegt';
  }

  @override
  String get storageFinish => 'Abschließen';

  @override
  String get settingsAbout => 'Über die App & Datenschutz';

  @override
  String get aboutTagline => 'Eine Sekunde pro Tag, ein Video pro Monat.';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutPrivacyPolicy => 'Datenschutzerklärung';

  @override
  String get aboutLicenses => 'Open-Source-Lizenzen';

  @override
  String get privacyTitle => 'Datenschutzerklärung';

  @override
  String get privacyStaysOnPhone => 'Deine Fotos und Videos bleiben auf diesem Gerät.';

  @override
  String get privacyNothingCollected =>
      'Nichts wird gesammelt, gesendet oder geteilt – außer dem, was du selbst teilst.';

  @override
  String get privacyNoInternet => '1s Diary hat keinen Internetzugriff.';

  @override
  String get privacyUninstall =>
      'Wenn du die App deinstallierst, wird alles gelöscht, was sie gespeichert hat. Videos, die du in deiner Galerie gespeichert oder geteilt hast, bleiben dort, wo du sie abgelegt hast.';

  @override
  String get tourSkip => 'Überspringen';

  @override
  String get tourNext => 'Weiter';

  @override
  String tourPage(int page, int count) {
    return 'Seite $page von $count';
  }

  @override
  String get tourWelcomeTitle => 'Willkommen bei 1s Diary';

  @override
  String get tourWelcomeBody =>
      'Eine Sekunde pro Tag, ein Video pro Monat – für jedes deiner Kinder.';

  @override
  String get tourShareTitle => 'Fotos & Videos teilen';

  @override
  String get tourShareBody =>
      'In deiner Galerie, Google Fotos oder WhatsApp: Fotos und Videos auswählen → Teilen → 1s Diary.';

  @override
  String get tourChildTitle => 'Wähle das Kind';

  @override
  String get tourChildBody =>
      'Alles kommt auf den Tag, an dem es aufgenommen wurde. Im Kalender kannst du jeden Tag jederzeit ändern.';

  @override
  String get tourAddMyChildren => 'Meine Kinder hinzufügen';

  @override
  String get tourLetsGo => 'Los geht\'s';

  @override
  String get tipGotIt => 'Verstanden';

  @override
  String get tipCalendar =>
      'Tippe auf einen Tag, um seine Sekunde zu wählen oder einen Clip auszuleihen. Das kleine Symbol zeigt Video, bewegtes Foto oder Foto; der Pfeil markiert einen ausgeliehenen Clip; +1 zählt Reserven.';

  @override
  String get tipDayEditor =>
      'Zieh den gelben Kasten, um die Sekunde zu wählen. Wische, um zum nächsten Tag zu gehen. Orange zeigt, wie laut es ist.';

  @override
  String get tipReceive => 'Wähle das Kind, für das diese Dateien sind.';

  @override
  String get tipUncertainDate =>
      'Dieses Datum ist geschätzt, z. B. von WhatsApp. Tippe darauf, um es zu bestätigen oder zu ändern.';
}
