// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get cancel => 'Abbrechen';

  @override
  String get ok => 'OK';

  @override
  String get delete => 'Löschen';

  @override
  String get done => 'Fertig';

  @override
  String get rename => 'Umbenennen';

  @override
  String get move => 'Verschieben';

  @override
  String get share => 'Teilen';

  @override
  String get create => 'Anlegen';

  @override
  String get remove => 'Entfernen';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String get show => 'Anzeigen';

  @override
  String get hide => 'Verbergen';

  @override
  String get actions => 'Aktionen';

  @override
  String get settings => 'Einstellungen';

  @override
  String errorWithDetails(String error) {
    return 'Fehler: $error';
  }

  @override
  String get aboutApp => 'Über OpenScanner';

  @override
  String get aboutText =>
      'Dokumente scannen, verbessern, als PDF teilen und Text erkennen.\n\nOhne Werbung, ohne Konto, ohne Cloud. Alle Daten bleiben auf deinem Gerät.';

  @override
  String get search => 'Suchen';

  @override
  String get closeSearch => 'Suche schließen';

  @override
  String get searchHint => 'Name oder erkannter Text';

  @override
  String get sortNewest => 'Neueste zuerst';

  @override
  String get sortOldest => 'Älteste zuerst';

  @override
  String get sortByName => 'Nach Name';

  @override
  String get noMatchingDocuments => 'Keine passenden Dokumente gefunden.';

  @override
  String get folderEmpty => 'Dieser Ordner ist leer.';

  @override
  String get noDocumentsYet => 'Noch keine Dokumente';

  @override
  String get emptyHintCamera => 'Tippe auf „Scannen“, um dein erstes Dokument zu erfassen.';

  @override
  String get emptyHintImport => 'Importiere Bilder, um ein Dokument anzulegen.';

  @override
  String get scan => 'Scannen';

  @override
  String get scanIdCard => 'Ausweis scannen';

  @override
  String get importImages => 'Bilder importieren';

  @override
  String get importAction => 'Importieren';

  @override
  String documentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dokumente',
      one: '1 Dokument',
    );
    return '$_temp0';
  }

  @override
  String get deleteDocument => 'Dokument löschen';

  @override
  String get deleteDocumentTitle => 'Dokument löschen?';

  @override
  String deleteDocumentMessage(String name) {
    return '„$name“ wird mit allen Seiten endgültig gelöscht.';
  }

  @override
  String get newFolder => 'Neuer Ordner';

  @override
  String get newFolderEllipsis => 'Neuer Ordner …';

  @override
  String get renameFolder => 'Ordner umbenennen';

  @override
  String get deleteFolder => 'Ordner löschen';

  @override
  String get deleteFolderTitle => 'Ordner löschen?';

  @override
  String deleteFolderMessage(String name) {
    return 'Der Ordner „$name“ wird gelöscht. Die enthaltenen Dokumente bleiben erhalten und wandern auf die Hauptebene.';
  }

  @override
  String get moveTo => 'Verschieben nach';

  @override
  String get topLevel => 'Hauptebene';

  @override
  String scannerStartFailed(String error) {
    return 'Scanner konnte nicht gestartet werden: $error';
  }

  @override
  String imagesFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bilder konnten nicht gelesen werden.',
      one: '1 Bild konnte nicht gelesen werden.',
    );
    return '$_temp0';
  }

  @override
  String get processingPages => 'Seiten werden verarbeitet …';

  @override
  String get addingPages => 'Seiten werden hinzugefügt …';

  @override
  String get idCardIntro =>
      'Scanne nacheinander die Vorder- und die Rückseite der Karte. Beide Seiten werden in Originalgröße (85,6 × 54 mm) auf eine A4-Seite gesetzt.\n\nTipp: Karte auf einen dunklen Untergrund legen.';

  @override
  String get start => 'Los';

  @override
  String get creatingIdCardPage => 'Ausweisseite wird erstellt …';

  @override
  String idCardDocumentName(String date) {
    return 'Ausweis $date';
  }

  @override
  String get idCardBackMissing => 'Nur eine Seite gescannt – Rückseite fehlt.';

  @override
  String get filterAllPages => 'Filter für alle Seiten';

  @override
  String get applyingFilter => 'Filter wird angewendet …';

  @override
  String get noPagesHint => 'Keine Seiten. Füge über die Leiste unten welche hinzu.';

  @override
  String get textAction => 'Text';

  @override
  String get filterOriginal => 'Original';

  @override
  String get filterEnhanced => 'Verbessert';

  @override
  String get filterGrayscale => 'Graustufen';

  @override
  String get filterBlackWhite => 'Schwarzweiß';

  @override
  String get documentHasNoPages => 'Das Dokument enthält keine Seiten.';

  @override
  String get shareAsPdf => 'Als PDF teilen';

  @override
  String pagesInOneFile(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten in einer Datei',
      one: '1 Seite in einer Datei',
    );
    return '$_temp0';
  }

  @override
  String get shareAsSearchablePdf => 'Als durchsuchbares PDF teilen';

  @override
  String get searchablePdfSubtitle => 'Mit erkanntem Text – kopier- und durchsuchbar';

  @override
  String get shareAsPasswordPdf => 'Als PDF mit Passwort teilen';

  @override
  String get aes256Encrypted => 'AES-256 verschlüsselt';

  @override
  String get shareAsJpg => 'Als JPG teilen';

  @override
  String imageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bilder',
      one: 'Ein Bild',
    );
    return '$_temp0';
  }

  @override
  String get recognizingAndCreatingPdf => 'Text wird erkannt und PDF erstellt …';

  @override
  String get creatingPdf => 'PDF wird erstellt …';

  @override
  String shareFailed(String error) {
    return 'Teilen fehlgeschlagen: $error';
  }

  @override
  String get passwordTooShort => 'Mindestens 4 Zeichen.';

  @override
  String get passwordsDoNotMatch => 'Die Passwörter stimmen nicht überein.';

  @override
  String get pdfPassword => 'PDF-Passwort';

  @override
  String get pdfPasswordInfo =>
      'Das PDF lässt sich nur mit diesem Passwort öffnen. Es wird nirgends gespeichert – bitte merken.';

  @override
  String get password => 'Passwort';

  @override
  String get repeatPassword => 'Wiederholen';

  @override
  String get searchableWithText => 'Durchsuchbar (mit erkanntem Text)';

  @override
  String get createPdf => 'Erstellen';

  @override
  String get apiKeySaved => 'API-Schlüssel sicher gespeichert.';

  @override
  String get deleteApiKeyTitle => 'API-Schlüssel löschen?';

  @override
  String get deleteApiKeyMessage =>
      'Die KI-Texterkennung ist danach nicht mehr nutzbar, bis du einen neuen Schlüssel einträgst.';

  @override
  String connectionOkModelAvailable(String model) {
    return 'Verbindung ok – Modell „$model“ ist verfügbar.';
  }

  @override
  String connectionOkModelMissing(String model, int count) {
    return 'Verbindung ok, aber Modell „$model“ fehlt in der Liste ($count Modelle).';
  }

  @override
  String get scannerSection => 'Scanner';

  @override
  String get liveScanner => 'Live-Scanner';

  @override
  String get liveScannerSubtitle =>
      'Erkennt die Seite live, nimmt automatisch auf und überspringt doppelte Seiten. Aus: Scanner von Google bzw. Apple.';

  @override
  String get aiOcrSection => 'KI-Texterkennung (OpenAI)';

  @override
  String get aiOcrInfo =>
      'Optional für Handschrift und schwierige Vorlagen. Seiten werden nur gesendet, wenn du im Text-Bildschirm ausdrücklich auf „KI-Erkennung“ tippst. Die normale Texterkennung bleibt komplett offline.\n\nDie Nutzung der OpenAI-API ist kostenpflichtig und wird über deinen eigenen Schlüssel abgerechnet.';

  @override
  String get apiKeyStored => 'API-Schlüssel gespeichert';

  @override
  String get apiKeyStoredSubtitle => 'Sicher im Schlüsselspeicher des Geräts';

  @override
  String get apiKey => 'API-Schlüssel';

  @override
  String get saveKey => 'Schlüssel speichern';

  @override
  String get model => 'Modell';

  @override
  String get loadModels => 'Verfügbare Modelle laden';

  @override
  String get serverAddress => 'Server-Adresse';

  @override
  String get serverAddressHelper => 'Für OpenAI-kompatible Server (z. B. Ollama, LM Studio) ändern';

  @override
  String get resetToOpenAi => 'Auf OpenAI zurücksetzen';

  @override
  String get askBeforeSending => 'Vor dem Senden nachfragen';

  @override
  String get testConnection => 'Verbindung testen';

  @override
  String get searchModel => 'Modell suchen';

  @override
  String get apiKeyMissingTitle => 'API-Schlüssel fehlt';

  @override
  String get apiKeyMissingMessage =>
      'Für die KI-Erkennung wird ein OpenAI-API-Schlüssel benötigt. Jetzt in den Einstellungen eintragen?';

  @override
  String get sendPagesTitle => 'Seiten senden?';

  @override
  String sendPagesMessage(int count, String host, String model) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten werden',
      one: '1 Seite wird',
    );
    return '$_temp0 als Bild an $host gesendet (Modell $model) und dort ausgewertet.';
  }

  @override
  String get sendPagesCostNotice => 'Das verursacht Kosten auf deinem OpenAI-Konto.';

  @override
  String get dontAskAgain => 'Nicht mehr fragen';

  @override
  String get send => 'Senden';

  @override
  String get textCopied => 'Text kopiert';

  @override
  String get recognizedText => 'Erkannter Text';

  @override
  String get recognizeAgain => 'Erneut erkennen';

  @override
  String get copy => 'Kopieren';

  @override
  String get offline => 'Offline';

  @override
  String get aiRecognition => 'KI-Erkennung';

  @override
  String get aiReadingText => 'KI liest den Text …';

  @override
  String get recognizingText => 'Text wird erkannt …';

  @override
  String ocrFailed(String error) {
    return 'Texterkennung fehlgeschlagen:\n$error';
  }

  @override
  String get aiPendingInfo =>
      'Die KI-Erkennung liest auch Handschrift, sendet die Seiten dafür aber an den eingestellten Server.';

  @override
  String get recognizeWithAi => 'Mit KI erkennen';

  @override
  String get noTextFound => 'Kein Text gefunden.';

  @override
  String pageHeader(int page) {
    return '--- Seite $page ---';
  }

  @override
  String get aiNoConnection => 'Keine Verbindung zum Server.';

  @override
  String aiConnectionError(String details) {
    return 'Verbindungsfehler: $details';
  }

  @override
  String get aiEmptyResponse => 'Leere Antwort vom Server.';

  @override
  String get aiNoText => 'Das Modell hat keinen Text geliefert.';

  @override
  String get aiUnauthorized => 'API-Schlüssel ungültig oder fehlt.';

  @override
  String get aiForbidden => 'Kein Zugriff auf dieses Modell bzw. diese Funktion.';

  @override
  String get aiNotFound => 'Modell oder Adresse nicht gefunden – Einstellungen prüfen.';

  @override
  String get aiRateLimited => 'Rate-Limit erreicht oder Guthaben aufgebraucht.';

  @override
  String aiServerError(int status) {
    return 'Der Server hat einen Fehler gemeldet ($status).';
  }

  @override
  String aiRequestFailed(int status) {
    return 'Anfrage fehlgeschlagen ($status).';
  }

  @override
  String previewFailed(String error) {
    return 'Vorschau fehlgeschlagen: $error';
  }

  @override
  String get savingPage => 'Seite wird gespeichert …';

  @override
  String get editPage => 'Seite bearbeiten';

  @override
  String get rotateLeft => 'Nach links drehen';

  @override
  String get rotateRight => 'Nach rechts drehen';

  @override
  String get insertSignature => 'Unterschrift einfügen';

  @override
  String get deleteSignature => 'Unterschrift löschen';

  @override
  String get newSignature => 'Neue Unterschrift';

  @override
  String get removeSignaturesFromPage => 'Unterschriften von dieser Seite entfernen';

  @override
  String get removing => 'Wird entfernt …';

  @override
  String get deletePageTitle => 'Seite löschen?';

  @override
  String get deletePageMessage => 'Die Seite wird endgültig entfernt.';

  @override
  String pageOf(int current, int total) {
    return 'Seite $current von $total';
  }

  @override
  String get edit => 'Bearbeiten';

  @override
  String get crop => 'Zuschneiden';

  @override
  String get sign => 'Unterschreiben';

  @override
  String get recognizeTextAction => 'Text erkennen';

  @override
  String get sharePage => 'Seite teilen';

  @override
  String get noCameraFound => 'Keine Kamera gefunden.';

  @override
  String get cameraAccessDenied =>
      'Kein Zugriff auf die Kamera. Bitte in den Systemeinstellungen erlauben.';

  @override
  String cameraError(String error) {
    return 'Kamera-Fehler: $error';
  }

  @override
  String maxPagesLimit(int count) {
    return 'Maximal $count Seiten.';
  }

  @override
  String captureFailed(String error) {
    return 'Aufnahme fehlgeschlagen: $error';
  }

  @override
  String duplicateSkipped(int page) {
    return 'Doppelt – gleicht Seite $page, übersprungen.';
  }

  @override
  String get keep => 'Behalten';

  @override
  String removePageTitle(int page) {
    return 'Seite $page entfernen?';
  }

  @override
  String get captureDiscardedMessage => 'Die Aufnahme wird verworfen.';

  @override
  String get evaluatingPages => 'Seiten werden ausgewertet …';

  @override
  String get cancelScanTitle => 'Scan abbrechen?';

  @override
  String capturedPagesDiscarded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count aufgenommene Seiten werden verworfen.',
      one: '1 aufgenommene Seite wird verworfen.',
    );
    return '$_temp0';
  }

  @override
  String get discard => 'Verwerfen';

  @override
  String get torchUnavailable => 'Licht nicht verfügbar.';

  @override
  String get maxPagesReached => 'Maximale Seitenzahl erreicht';

  @override
  String get holdPageInView => 'Seite ins Bild halten';

  @override
  String get holdNextPageInView => 'Nächste Seite ins Bild halten';

  @override
  String get capturedNextPage => 'Aufgenommen ✓  Nächste Seite';

  @override
  String pageAlreadyScanned(int page) {
    return 'Seite $page ist schon gescannt';
  }

  @override
  String get holdSteady => 'Ruhig halten …';

  @override
  String get pressShutter => 'Auslöser drücken';

  @override
  String get torchOff => 'Licht aus';

  @override
  String get torchOn => 'Licht an';

  @override
  String get liveScanHint =>
      'Blatt auf dunklen Untergrund legen oder davor halten.\nDie Aufnahme erfolgt automatisch.';

  @override
  String get autoCapture => 'Auto';

  @override
  String doneWithCount(int count) {
    return 'Fertig ($count)';
  }

  @override
  String imageLoadFailed(String error) {
    return 'Bild konnte nicht geladen werden: $error';
  }

  @override
  String get cropTooSmall => 'Der Ausschnitt ist zu klein.';

  @override
  String get croppingPage => 'Seite wird zugeschnitten …';

  @override
  String get wholeImage => 'Ganzes Bild';

  @override
  String get signFirst => 'Bitte zuerst unterschreiben.';

  @override
  String get undo => 'Rückgängig';

  @override
  String get clear => 'Leeren';

  @override
  String get inkColor => 'Farbe';

  @override
  String get signInWhiteArea => 'Im weißen Feld unterschreiben';

  @override
  String get insertingSignature => 'Unterschrift wird eingefügt …';

  @override
  String get placeSignature => 'Unterschrift platzieren';

  @override
  String get insert => 'Einfügen';

  @override
  String get size => 'Größe';

  @override
  String todayAt(String time) {
    return 'Heute, $time';
  }

  @override
  String yesterdayAt(String time) {
    return 'Gestern, $time';
  }

  @override
  String pageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return '$_temp0';
  }

  @override
  String get foldersSection => 'Ordner';

  @override
  String get documentsSection => 'Dokumente';

  @override
  String get sort => 'Sortieren';

  @override
  String get more => 'Mehr';

  @override
  String get reorderHint => 'Lange drücken und ziehen zum Sortieren';

  @override
  String shareSheetTitle(String name) {
    return '„$name“ teilen';
  }

  @override
  String get aboutSection => 'Info';

  @override
  String get recentSection => 'Zuletzt bearbeitet';

  @override
  String get allDocumentsSection => 'Alle Dokumente';

  @override
  String get idCardShort => 'Ausweis';

  @override
  String get tagline => 'Scannen. Verbessern. Teilen.';

  @override
  String nameSuggestion(String name) {
    return 'Namensvorschlag: $name';
  }

  @override
  String get apply => 'Übernehmen';

  @override
  String get suggestions => 'Vorschläge';

  @override
  String get lookingForSuggestions => 'Lese den Text für Vorschläge …';

  @override
  String get auto => 'Auto';

  @override
  String get autoTooltip =>
      'Bestes Zuschneiden, Ausrichten und den passenden Filter automatisch wählen';

  @override
  String get autoWorking => 'Optimiere Seite …';

  @override
  String get autoAllPages => 'Alle Seiten automatisch verbessern';

  @override
  String autoAllWorking(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return 'Optimiere $_temp0 …';
  }

  @override
  String get autoCropped => 'Seite zugeschnitten';

  @override
  String get autoRotated => 'gedreht';

  @override
  String autoFilterChosen(String filter) {
    return 'Filter: $filter';
  }

  @override
  String autoAllDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten optimiert',
      one: '1 Seite optimiert',
    );
    return '$_temp0';
  }

  @override
  String get factsTitle => 'Erkannte Angaben';

  @override
  String get factAmount => 'Betrag';

  @override
  String get factDate => 'Datum';

  @override
  String get factIban => 'IBAN';

  @override
  String get factTracking => 'Sendungsnummer';

  @override
  String get factPhone => 'Telefonnummer';

  @override
  String get factEmail => 'E-Mail-Adresse';

  @override
  String get factUrl => 'Link';

  @override
  String get factAddress => 'Adresse';

  @override
  String get factCall => 'Anrufen';

  @override
  String get factWriteMail => 'E-Mail schreiben';

  @override
  String get factOpenLink => 'Link öffnen';

  @override
  String get factOpenMap => 'In Karte zeigen';

  @override
  String factCopied(String value) {
    return 'Kopiert: $value';
  }

  @override
  String get factOpenFailed => 'Keine App zum Öffnen gefunden';

  @override
  String get factPayment => 'Überweisung';

  @override
  String get factWifi => 'WLAN';

  @override
  String get factContact => 'Kontakt';

  @override
  String get factCode => 'Code';

  @override
  String get factFromCode => 'aus QR-/Barcode';

  @override
  String get fieldRecipient => 'Empfänger';

  @override
  String get fieldReference => 'Verwendungszweck';

  @override
  String get fieldNetwork => 'Netzwerk';

  @override
  String get fieldPassword => 'Passwort';

  @override
  String get fieldName => 'Name';

  @override
  String get fieldOrganization => 'Firma';
}
