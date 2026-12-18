// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get cancel => 'Cancel';

  @override
  String get ok => 'OK';

  @override
  String get delete => 'Delete';

  @override
  String get done => 'Done';

  @override
  String get rename => 'Rename';

  @override
  String get move => 'Move';

  @override
  String get share => 'Share';

  @override
  String get create => 'Create';

  @override
  String get remove => 'Remove';

  @override
  String get retry => 'Try again';

  @override
  String get show => 'Show';

  @override
  String get hide => 'Hide';

  @override
  String get actions => 'Actions';

  @override
  String get settings => 'Settings';

  @override
  String errorWithDetails(String error) {
    return 'Error: $error';
  }

  @override
  String get aboutApp => 'About OpenScanner';

  @override
  String get aboutText =>
      'Scan documents, enhance them, share them as PDF and recognize text.\n\nNo ads, no account, no cloud. All data stays on your device.';

  @override
  String get search => 'Search';

  @override
  String get closeSearch => 'Close search';

  @override
  String get searchHint => 'Name or recognized text';

  @override
  String get sortNewest => 'Newest first';

  @override
  String get sortOldest => 'Oldest first';

  @override
  String get sortByName => 'By name';

  @override
  String get noMatchingDocuments => 'No matching documents found.';

  @override
  String get folderEmpty => 'This folder is empty.';

  @override
  String get noDocumentsYet => 'No documents yet';

  @override
  String get emptyHintCamera => 'Tap “Scan” to capture your first document.';

  @override
  String get emptyHintImport => 'Import images to create a document.';

  @override
  String get scan => 'Scan';

  @override
  String get scanIdCard => 'Scan ID card';

  @override
  String get importImages => 'Import images';

  @override
  String get importAction => 'Import';

  @override
  String documentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documents',
      one: '1 document',
    );
    return '$_temp0';
  }

  @override
  String get deleteDocument => 'Delete document';

  @override
  String get deleteDocumentTitle => 'Delete document?';

  @override
  String deleteDocumentMessage(String name) {
    return '“$name” will be permanently deleted with all its pages.';
  }

  @override
  String get newFolder => 'New folder';

  @override
  String get newFolderEllipsis => 'New folder …';

  @override
  String get renameFolder => 'Rename folder';

  @override
  String get deleteFolder => 'Delete folder';

  @override
  String get deleteFolderTitle => 'Delete folder?';

  @override
  String deleteFolderMessage(String name) {
    return 'The folder “$name” will be deleted. The documents in it are kept and moved to the top level.';
  }

  @override
  String get moveTo => 'Move to';

  @override
  String get topLevel => 'Top level';

  @override
  String scannerStartFailed(String error) {
    return 'Could not start the scanner: $error';
  }

  @override
  String imagesFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images could not be read.',
      one: '1 image could not be read.',
    );
    return '$_temp0';
  }

  @override
  String get processingPages => 'Processing pages …';

  @override
  String get addingPages => 'Adding pages …';

  @override
  String get idCardIntro =>
      'Scan the front and then the back of the card. Both sides are placed at their original size (85.6 × 54 mm) on one A4 page.\n\nTip: put the card on a dark surface.';

  @override
  String get start => 'Start';

  @override
  String get creatingIdCardPage => 'Creating ID card page …';

  @override
  String idCardDocumentName(String date) {
    return 'ID card $date';
  }

  @override
  String get idCardBackMissing => 'Only one side scanned – the back is missing.';

  @override
  String get filterAllPages => 'Filter for all pages';

  @override
  String get applyingFilter => 'Applying filter …';

  @override
  String get noPagesHint => 'No pages. Add some using the bar below.';

  @override
  String get textAction => 'Text';

  @override
  String get filterOriginal => 'Original';

  @override
  String get filterEnhanced => 'Enhanced';

  @override
  String get filterGrayscale => 'Grayscale';

  @override
  String get filterBlackWhite => 'Black & white';

  @override
  String get documentHasNoPages => 'The document has no pages.';

  @override
  String get shareAsPdf => 'Share as PDF';

  @override
  String pagesInOneFile(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages in one file',
      one: '1 page in one file',
    );
    return '$_temp0';
  }

  @override
  String get shareAsSearchablePdf => 'Share as searchable PDF';

  @override
  String get searchablePdfSubtitle => 'With recognized text – copyable and searchable';

  @override
  String get shareAsPasswordPdf => 'Share as password-protected PDF';

  @override
  String get aes256Encrypted => 'AES-256 encrypted';

  @override
  String get shareAsJpg => 'Share as JPG';

  @override
  String imageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images',
      one: 'One image',
    );
    return '$_temp0';
  }

  @override
  String get recognizingAndCreatingPdf => 'Recognizing text and creating PDF …';

  @override
  String get creatingPdf => 'Creating PDF …';

  @override
  String shareFailed(String error) {
    return 'Sharing failed: $error';
  }

  @override
  String get passwordTooShort => 'At least 4 characters.';

  @override
  String get passwordsDoNotMatch => 'The passwords do not match.';

  @override
  String get pdfPassword => 'PDF password';

  @override
  String get pdfPasswordInfo =>
      'The PDF can only be opened with this password. It is not stored anywhere – please remember it.';

  @override
  String get password => 'Password';

  @override
  String get repeatPassword => 'Repeat';

  @override
  String get searchableWithText => 'Searchable (with recognized text)';

  @override
  String get createPdf => 'Create';

  @override
  String get apiKeySaved => 'API key stored securely.';

  @override
  String get deleteApiKeyTitle => 'Delete API key?';

  @override
  String get deleteApiKeyMessage =>
      'AI text recognition can no longer be used until you enter a new key.';

  @override
  String connectionOkModelAvailable(String model) {
    return 'Connection OK – model “$model” is available.';
  }

  @override
  String connectionOkModelMissing(String model, int count) {
    return 'Connection OK, but model “$model” is not in the list ($count models).';
  }

  @override
  String get scannerSection => 'Scanner';

  @override
  String get liveScanner => 'Live scanner';

  @override
  String get liveScannerSubtitle =>
      'Detects the page live, captures automatically and skips duplicate pages. Off: scanner by Google or Apple.';

  @override
  String get aiOcrSection => 'AI text recognition (OpenAI)';

  @override
  String get aiOcrInfo =>
      'Optional, for handwriting and difficult originals. Pages are only sent when you explicitly tap “AI recognition” on the text screen. The regular text recognition stays completely offline.\n\nUsing the OpenAI API is not free and is billed to your own key.';

  @override
  String get apiKeyStored => 'API key stored';

  @override
  String get apiKeyStoredSubtitle => 'Secured in the device\'s key store';

  @override
  String get apiKey => 'API key';

  @override
  String get saveKey => 'Save key';

  @override
  String get model => 'Model';

  @override
  String get loadModels => 'Load available models';

  @override
  String get serverAddress => 'Server address';

  @override
  String get serverAddressHelper => 'Change for OpenAI-compatible servers (e.g. Ollama, LM Studio)';

  @override
  String get resetToOpenAi => 'Reset to OpenAI';

  @override
  String get askBeforeSending => 'Ask before sending';

  @override
  String get testConnection => 'Test connection';

  @override
  String get searchModel => 'Search model';

  @override
  String get apiKeyMissingTitle => 'API key missing';

  @override
  String get apiKeyMissingMessage =>
      'AI recognition needs an OpenAI API key. Enter it in the settings now?';

  @override
  String get sendPagesTitle => 'Send pages?';

  @override
  String sendPagesMessage(int count, String host, String model) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages are',
      one: '1 page is',
    );
    return '$_temp0 sent as images to $host (model $model) and processed there.';
  }

  @override
  String get sendPagesCostNotice => 'This incurs costs on your OpenAI account.';

  @override
  String get dontAskAgain => 'Don\'t ask again';

  @override
  String get send => 'Send';

  @override
  String get textCopied => 'Text copied';

  @override
  String get recognizedText => 'Recognized text';

  @override
  String get recognizeAgain => 'Recognize again';

  @override
  String get copy => 'Copy';

  @override
  String get offline => 'Offline';

  @override
  String get aiRecognition => 'AI recognition';

  @override
  String get aiReadingText => 'AI is reading the text …';

  @override
  String get recognizingText => 'Recognizing text …';

  @override
  String ocrFailed(String error) {
    return 'Text recognition failed:\n$error';
  }

  @override
  String get aiPendingInfo =>
      'AI recognition can also read handwriting, but it sends the pages to the configured server.';

  @override
  String get recognizeWithAi => 'Recognize with AI';

  @override
  String get noTextFound => 'No text found.';

  @override
  String pageHeader(int page) {
    return '--- Page $page ---';
  }

  @override
  String get aiNoConnection => 'No connection to the server.';

  @override
  String aiConnectionError(String details) {
    return 'Connection error: $details';
  }

  @override
  String get aiEmptyResponse => 'Empty response from the server.';

  @override
  String get aiNoText => 'The model did not return any text.';

  @override
  String get aiUnauthorized => 'API key invalid or missing.';

  @override
  String get aiForbidden => 'No access to this model or feature.';

  @override
  String get aiNotFound => 'Model or address not found – check the settings.';

  @override
  String get aiRateLimited => 'Rate limit reached or credit used up.';

  @override
  String aiServerError(int status) {
    return 'The server reported an error ($status).';
  }

  @override
  String aiRequestFailed(int status) {
    return 'Request failed ($status).';
  }

  @override
  String previewFailed(String error) {
    return 'Preview failed: $error';
  }

  @override
  String get savingPage => 'Saving page …';

  @override
  String get editPage => 'Edit page';

  @override
  String get rotateLeft => 'Rotate left';

  @override
  String get rotateRight => 'Rotate right';

  @override
  String get insertSignature => 'Insert signature';

  @override
  String get deleteSignature => 'Delete signature';

  @override
  String get newSignature => 'New signature';

  @override
  String get removeSignaturesFromPage => 'Remove signatures from this page';

  @override
  String get removing => 'Removing …';

  @override
  String get deletePageTitle => 'Delete page?';

  @override
  String get deletePageMessage => 'The page will be permanently removed.';

  @override
  String pageOf(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String get edit => 'Edit';

  @override
  String get crop => 'Crop';

  @override
  String get sign => 'Sign';

  @override
  String get recognizeTextAction => 'Recognize text';

  @override
  String get sharePage => 'Share page';

  @override
  String get noCameraFound => 'No camera found.';

  @override
  String get cameraAccessDenied =>
      'No access to the camera. Please allow it in the system settings.';

  @override
  String cameraError(String error) {
    return 'Camera error: $error';
  }

  @override
  String maxPagesLimit(int count) {
    return 'At most $count pages.';
  }

  @override
  String captureFailed(String error) {
    return 'Capture failed: $error';
  }

  @override
  String duplicateSkipped(int page) {
    return 'Duplicate – matches page $page, skipped.';
  }

  @override
  String get keep => 'Keep';

  @override
  String removePageTitle(int page) {
    return 'Remove page $page?';
  }

  @override
  String get captureDiscardedMessage => 'The capture will be discarded.';

  @override
  String get evaluatingPages => 'Processing pages …';

  @override
  String get cancelScanTitle => 'Cancel scan?';

  @override
  String capturedPagesDiscarded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count captured pages will be discarded.',
      one: '1 captured page will be discarded.',
    );
    return '$_temp0';
  }

  @override
  String get discard => 'Discard';

  @override
  String get torchUnavailable => 'Light not available.';

  @override
  String get maxPagesReached => 'Maximum number of pages reached';

  @override
  String get holdPageInView => 'Hold the page in view';

  @override
  String get holdNextPageInView => 'Hold the next page in view';

  @override
  String get capturedNextPage => 'Captured ✓  Next page';

  @override
  String pageAlreadyScanned(int page) {
    return 'Page $page is already scanned';
  }

  @override
  String get holdSteady => 'Hold steady …';

  @override
  String get pressShutter => 'Press the shutter';

  @override
  String get torchOff => 'Light off';

  @override
  String get torchOn => 'Light on';

  @override
  String get liveScanHint =>
      'Put the sheet on a dark surface or hold it in front of one.\nCapture happens automatically.';

  @override
  String get autoCapture => 'Auto';

  @override
  String doneWithCount(int count) {
    return 'Done ($count)';
  }

  @override
  String imageLoadFailed(String error) {
    return 'Could not load the image: $error';
  }

  @override
  String get cropTooSmall => 'The selection is too small.';

  @override
  String get croppingPage => 'Cropping page …';

  @override
  String get wholeImage => 'Whole image';

  @override
  String get signFirst => 'Please sign first.';

  @override
  String get undo => 'Undo';

  @override
  String get clear => 'Clear';

  @override
  String get inkColor => 'Color';

  @override
  String get signInWhiteArea => 'Sign in the white area';

  @override
  String get insertingSignature => 'Inserting signature …';

  @override
  String get placeSignature => 'Place signature';

  @override
  String get insert => 'Insert';

  @override
  String get size => 'Size';

  @override
  String todayAt(String time) {
    return 'Today, $time';
  }

  @override
  String yesterdayAt(String time) {
    return 'Yesterday, $time';
  }

  @override
  String pageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String get foldersSection => 'Folders';

  @override
  String get documentsSection => 'Documents';

  @override
  String get sort => 'Sort';

  @override
  String get more => 'More';

  @override
  String get reorderHint => 'Long-press and drag to reorder';

  @override
  String shareSheetTitle(String name) {
    return 'Share “$name”';
  }

  @override
  String get aboutSection => 'About';

  @override
  String get recentSection => 'Recently edited';

  @override
  String get allDocumentsSection => 'All documents';

  @override
  String get idCardShort => 'ID card';

  @override
  String get tagline => 'Scan. Enhance. Share.';

  @override
  String nameSuggestion(String name) {
    return 'Name suggestion: $name';
  }

  @override
  String get apply => 'Apply';

  @override
  String get suggestions => 'Suggestions';

  @override
  String get lookingForSuggestions => 'Reading the text for suggestions …';

  @override
  String get auto => 'Auto';

  @override
  String get autoTooltip => 'Automatically pick the best crop, orientation and filter';

  @override
  String get autoWorking => 'Optimizing page …';

  @override
  String get autoAllPages => 'Auto-enhance all pages';

  @override
  String autoAllWorking(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Optimizing $_temp0 …';
  }

  @override
  String get autoCropped => 'page cropped';

  @override
  String get autoRotated => 'rotated';

  @override
  String autoFilterChosen(String filter) {
    return 'filter: $filter';
  }

  @override
  String autoAllDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages optimized',
      one: '1 page optimized',
    );
    return '$_temp0';
  }

  @override
  String get factsTitle => 'Details found';

  @override
  String get factAmount => 'Amount';

  @override
  String get factDate => 'Date';

  @override
  String get factIban => 'IBAN';

  @override
  String get factTracking => 'Tracking number';

  @override
  String get factPhone => 'Phone number';

  @override
  String get factEmail => 'Email address';

  @override
  String get factUrl => 'Link';

  @override
  String get factAddress => 'Address';

  @override
  String get factCall => 'Call';

  @override
  String get factWriteMail => 'Write email';

  @override
  String get factOpenLink => 'Open link';

  @override
  String get factOpenMap => 'Show on map';

  @override
  String factCopied(String value) {
    return 'Copied: $value';
  }

  @override
  String get factOpenFailed => 'No app found to open this';

  @override
  String get factPayment => 'Payment';

  @override
  String get factWifi => 'Wi-Fi';

  @override
  String get factContact => 'Contact';

  @override
  String get factCode => 'Code';

  @override
  String get factFromCode => 'from QR code/barcode';

  @override
  String get fieldRecipient => 'Recipient';

  @override
  String get fieldReference => 'Reference';

  @override
  String get fieldNetwork => 'Network';

  @override
  String get fieldPassword => 'Password';

  @override
  String get fieldName => 'Name';

  @override
  String get fieldOrganization => 'Organization';
}
