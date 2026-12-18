import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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
  static const List<Locale> supportedLocales = <Locale>[Locale('de'), Locale('en')];

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @move.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get move;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @show.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get show;

  /// No description provided for @hide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get hide;

  /// No description provided for @actions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get actions;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @errorWithDetails.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String errorWithDetails(String error);

  /// No description provided for @aboutApp.
  ///
  /// In en, this message translates to:
  /// **'About OpenScanner'**
  String get aboutApp;

  /// No description provided for @aboutText.
  ///
  /// In en, this message translates to:
  /// **'Scan documents, enhance them, share them as PDF and recognize text.\n\nNo ads, no account, no cloud. All data stays on your device.'**
  String get aboutText;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @closeSearch.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get closeSearch;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Name or recognized text'**
  String get searchHint;

  /// No description provided for @sortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get sortNewest;

  /// No description provided for @sortOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get sortOldest;

  /// No description provided for @sortByName.
  ///
  /// In en, this message translates to:
  /// **'By name'**
  String get sortByName;

  /// No description provided for @noMatchingDocuments.
  ///
  /// In en, this message translates to:
  /// **'No matching documents found.'**
  String get noMatchingDocuments;

  /// No description provided for @folderEmpty.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty.'**
  String get folderEmpty;

  /// No description provided for @noDocumentsYet.
  ///
  /// In en, this message translates to:
  /// **'No documents yet'**
  String get noDocumentsYet;

  /// No description provided for @emptyHintCamera.
  ///
  /// In en, this message translates to:
  /// **'Tap “Scan” to capture your first document.'**
  String get emptyHintCamera;

  /// No description provided for @emptyHintImport.
  ///
  /// In en, this message translates to:
  /// **'Import images to create a document.'**
  String get emptyHintImport;

  /// No description provided for @scan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get scan;

  /// No description provided for @scanIdCard.
  ///
  /// In en, this message translates to:
  /// **'Scan ID card'**
  String get scanIdCard;

  /// No description provided for @importImages.
  ///
  /// In en, this message translates to:
  /// **'Import images'**
  String get importImages;

  /// No description provided for @importAction.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importAction;

  /// No description provided for @documentCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 document} other{{count} documents}}'**
  String documentCount(int count);

  /// No description provided for @deleteDocument.
  ///
  /// In en, this message translates to:
  /// **'Delete document'**
  String get deleteDocument;

  /// No description provided for @deleteDocumentTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete document?'**
  String get deleteDocumentTitle;

  /// No description provided for @deleteDocumentMessage.
  ///
  /// In en, this message translates to:
  /// **'“{name}” will be permanently deleted with all its pages.'**
  String deleteDocumentMessage(String name);

  /// No description provided for @newFolder.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get newFolder;

  /// No description provided for @newFolderEllipsis.
  ///
  /// In en, this message translates to:
  /// **'New folder …'**
  String get newFolderEllipsis;

  /// No description provided for @renameFolder.
  ///
  /// In en, this message translates to:
  /// **'Rename folder'**
  String get renameFolder;

  /// No description provided for @deleteFolder.
  ///
  /// In en, this message translates to:
  /// **'Delete folder'**
  String get deleteFolder;

  /// No description provided for @deleteFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete folder?'**
  String get deleteFolderTitle;

  /// No description provided for @deleteFolderMessage.
  ///
  /// In en, this message translates to:
  /// **'The folder “{name}” will be deleted. The documents in it are kept and moved to the top level.'**
  String deleteFolderMessage(String name);

  /// No description provided for @moveTo.
  ///
  /// In en, this message translates to:
  /// **'Move to'**
  String get moveTo;

  /// No description provided for @topLevel.
  ///
  /// In en, this message translates to:
  /// **'Top level'**
  String get topLevel;

  /// No description provided for @scannerStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start the scanner: {error}'**
  String scannerStartFailed(String error);

  /// No description provided for @imagesFailed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 image could not be read.} other{{count} images could not be read.}}'**
  String imagesFailed(int count);

  /// No description provided for @processingPages.
  ///
  /// In en, this message translates to:
  /// **'Processing pages …'**
  String get processingPages;

  /// No description provided for @addingPages.
  ///
  /// In en, this message translates to:
  /// **'Adding pages …'**
  String get addingPages;

  /// No description provided for @idCardIntro.
  ///
  /// In en, this message translates to:
  /// **'Scan the front and then the back of the card. Both sides are placed at their original size (85.6 × 54 mm) on one A4 page.\n\nTip: put the card on a dark surface.'**
  String get idCardIntro;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @creatingIdCardPage.
  ///
  /// In en, this message translates to:
  /// **'Creating ID card page …'**
  String get creatingIdCardPage;

  /// No description provided for @idCardDocumentName.
  ///
  /// In en, this message translates to:
  /// **'ID card {date}'**
  String idCardDocumentName(String date);

  /// No description provided for @idCardBackMissing.
  ///
  /// In en, this message translates to:
  /// **'Only one side scanned – the back is missing.'**
  String get idCardBackMissing;

  /// No description provided for @filterAllPages.
  ///
  /// In en, this message translates to:
  /// **'Filter for all pages'**
  String get filterAllPages;

  /// No description provided for @applyingFilter.
  ///
  /// In en, this message translates to:
  /// **'Applying filter …'**
  String get applyingFilter;

  /// No description provided for @noPagesHint.
  ///
  /// In en, this message translates to:
  /// **'No pages. Add some using the bar below.'**
  String get noPagesHint;

  /// No description provided for @textAction.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get textAction;

  /// No description provided for @filterOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get filterOriginal;

  /// No description provided for @filterEnhanced.
  ///
  /// In en, this message translates to:
  /// **'Enhanced'**
  String get filterEnhanced;

  /// No description provided for @filterGrayscale.
  ///
  /// In en, this message translates to:
  /// **'Grayscale'**
  String get filterGrayscale;

  /// No description provided for @filterBlackWhite.
  ///
  /// In en, this message translates to:
  /// **'Black & white'**
  String get filterBlackWhite;

  /// No description provided for @documentHasNoPages.
  ///
  /// In en, this message translates to:
  /// **'The document has no pages.'**
  String get documentHasNoPages;

  /// No description provided for @shareAsPdf.
  ///
  /// In en, this message translates to:
  /// **'Share as PDF'**
  String get shareAsPdf;

  /// No description provided for @pagesInOneFile.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page in one file} other{{count} pages in one file}}'**
  String pagesInOneFile(int count);

  /// No description provided for @shareAsSearchablePdf.
  ///
  /// In en, this message translates to:
  /// **'Share as searchable PDF'**
  String get shareAsSearchablePdf;

  /// No description provided for @searchablePdfSubtitle.
  ///
  /// In en, this message translates to:
  /// **'With recognized text – copyable and searchable'**
  String get searchablePdfSubtitle;

  /// No description provided for @shareAsPasswordPdf.
  ///
  /// In en, this message translates to:
  /// **'Share as password-protected PDF'**
  String get shareAsPasswordPdf;

  /// No description provided for @aes256Encrypted.
  ///
  /// In en, this message translates to:
  /// **'AES-256 encrypted'**
  String get aes256Encrypted;

  /// No description provided for @shareAsJpg.
  ///
  /// In en, this message translates to:
  /// **'Share as JPG'**
  String get shareAsJpg;

  /// No description provided for @imageCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One image} other{{count} images}}'**
  String imageCount(int count);

  /// No description provided for @recognizingAndCreatingPdf.
  ///
  /// In en, this message translates to:
  /// **'Recognizing text and creating PDF …'**
  String get recognizingAndCreatingPdf;

  /// No description provided for @creatingPdf.
  ///
  /// In en, this message translates to:
  /// **'Creating PDF …'**
  String get creatingPdf;

  /// No description provided for @shareFailed.
  ///
  /// In en, this message translates to:
  /// **'Sharing failed: {error}'**
  String shareFailed(String error);

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'At least 4 characters.'**
  String get passwordTooShort;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords do not match.'**
  String get passwordsDoNotMatch;

  /// No description provided for @pdfPassword.
  ///
  /// In en, this message translates to:
  /// **'PDF password'**
  String get pdfPassword;

  /// No description provided for @pdfPasswordInfo.
  ///
  /// In en, this message translates to:
  /// **'The PDF can only be opened with this password. It is not stored anywhere – please remember it.'**
  String get pdfPasswordInfo;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @repeatPassword.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeatPassword;

  /// No description provided for @searchableWithText.
  ///
  /// In en, this message translates to:
  /// **'Searchable (with recognized text)'**
  String get searchableWithText;

  /// No description provided for @createPdf.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get createPdf;

  /// No description provided for @apiKeySaved.
  ///
  /// In en, this message translates to:
  /// **'API key stored securely.'**
  String get apiKeySaved;

  /// No description provided for @deleteApiKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete API key?'**
  String get deleteApiKeyTitle;

  /// No description provided for @deleteApiKeyMessage.
  ///
  /// In en, this message translates to:
  /// **'AI text recognition can no longer be used until you enter a new key.'**
  String get deleteApiKeyMessage;

  /// No description provided for @connectionOkModelAvailable.
  ///
  /// In en, this message translates to:
  /// **'Connection OK – model “{model}” is available.'**
  String connectionOkModelAvailable(String model);

  /// No description provided for @connectionOkModelMissing.
  ///
  /// In en, this message translates to:
  /// **'Connection OK, but model “{model}” is not in the list ({count} models).'**
  String connectionOkModelMissing(String model, int count);

  /// No description provided for @scannerSection.
  ///
  /// In en, this message translates to:
  /// **'Scanner'**
  String get scannerSection;

  /// No description provided for @liveScanner.
  ///
  /// In en, this message translates to:
  /// **'Live scanner'**
  String get liveScanner;

  /// No description provided for @liveScannerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Detects the page live, captures automatically and skips duplicate pages. Off: scanner by Google or Apple.'**
  String get liveScannerSubtitle;

  /// No description provided for @aiOcrSection.
  ///
  /// In en, this message translates to:
  /// **'AI text recognition (OpenAI)'**
  String get aiOcrSection;

  /// No description provided for @aiOcrInfo.
  ///
  /// In en, this message translates to:
  /// **'Optional, for handwriting and difficult originals. Pages are only sent when you explicitly tap “AI recognition” on the text screen. The regular text recognition stays completely offline.\n\nUsing the OpenAI API is not free and is billed to your own key.'**
  String get aiOcrInfo;

  /// No description provided for @apiKeyStored.
  ///
  /// In en, this message translates to:
  /// **'API key stored'**
  String get apiKeyStored;

  /// No description provided for @apiKeyStoredSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Secured in the device\'s key store'**
  String get apiKeyStoredSubtitle;

  /// No description provided for @apiKey.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get apiKey;

  /// No description provided for @saveKey.
  ///
  /// In en, this message translates to:
  /// **'Save key'**
  String get saveKey;

  /// No description provided for @model.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get model;

  /// No description provided for @loadModels.
  ///
  /// In en, this message translates to:
  /// **'Load available models'**
  String get loadModels;

  /// No description provided for @serverAddress.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get serverAddress;

  /// No description provided for @serverAddressHelper.
  ///
  /// In en, this message translates to:
  /// **'Change for OpenAI-compatible servers (e.g. Ollama, LM Studio)'**
  String get serverAddressHelper;

  /// No description provided for @resetToOpenAi.
  ///
  /// In en, this message translates to:
  /// **'Reset to OpenAI'**
  String get resetToOpenAi;

  /// No description provided for @askBeforeSending.
  ///
  /// In en, this message translates to:
  /// **'Ask before sending'**
  String get askBeforeSending;

  /// No description provided for @testConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get testConnection;

  /// No description provided for @searchModel.
  ///
  /// In en, this message translates to:
  /// **'Search model'**
  String get searchModel;

  /// No description provided for @apiKeyMissingTitle.
  ///
  /// In en, this message translates to:
  /// **'API key missing'**
  String get apiKeyMissingTitle;

  /// No description provided for @apiKeyMissingMessage.
  ///
  /// In en, this message translates to:
  /// **'AI recognition needs an OpenAI API key. Enter it in the settings now?'**
  String get apiKeyMissingMessage;

  /// No description provided for @sendPagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Send pages?'**
  String get sendPagesTitle;

  /// No description provided for @sendPagesMessage.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page is} other{{count} pages are}} sent as images to {host} (model {model}) and processed there.'**
  String sendPagesMessage(int count, String host, String model);

  /// No description provided for @sendPagesCostNotice.
  ///
  /// In en, this message translates to:
  /// **'This incurs costs on your OpenAI account.'**
  String get sendPagesCostNotice;

  /// No description provided for @dontAskAgain.
  ///
  /// In en, this message translates to:
  /// **'Don\'t ask again'**
  String get dontAskAgain;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @textCopied.
  ///
  /// In en, this message translates to:
  /// **'Text copied'**
  String get textCopied;

  /// No description provided for @recognizedText.
  ///
  /// In en, this message translates to:
  /// **'Recognized text'**
  String get recognizedText;

  /// No description provided for @recognizeAgain.
  ///
  /// In en, this message translates to:
  /// **'Recognize again'**
  String get recognizeAgain;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @offline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offline;

  /// No description provided for @aiRecognition.
  ///
  /// In en, this message translates to:
  /// **'AI recognition'**
  String get aiRecognition;

  /// No description provided for @aiReadingText.
  ///
  /// In en, this message translates to:
  /// **'AI is reading the text …'**
  String get aiReadingText;

  /// No description provided for @recognizingText.
  ///
  /// In en, this message translates to:
  /// **'Recognizing text …'**
  String get recognizingText;

  /// No description provided for @ocrFailed.
  ///
  /// In en, this message translates to:
  /// **'Text recognition failed:\n{error}'**
  String ocrFailed(String error);

  /// No description provided for @aiPendingInfo.
  ///
  /// In en, this message translates to:
  /// **'AI recognition can also read handwriting, but it sends the pages to the configured server.'**
  String get aiPendingInfo;

  /// No description provided for @recognizeWithAi.
  ///
  /// In en, this message translates to:
  /// **'Recognize with AI'**
  String get recognizeWithAi;

  /// No description provided for @noTextFound.
  ///
  /// In en, this message translates to:
  /// **'No text found.'**
  String get noTextFound;

  /// No description provided for @pageHeader.
  ///
  /// In en, this message translates to:
  /// **'--- Page {page} ---'**
  String pageHeader(int page);

  /// No description provided for @aiNoConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection to the server.'**
  String get aiNoConnection;

  /// No description provided for @aiConnectionError.
  ///
  /// In en, this message translates to:
  /// **'Connection error: {details}'**
  String aiConnectionError(String details);

  /// No description provided for @aiEmptyResponse.
  ///
  /// In en, this message translates to:
  /// **'Empty response from the server.'**
  String get aiEmptyResponse;

  /// No description provided for @aiNoText.
  ///
  /// In en, this message translates to:
  /// **'The model did not return any text.'**
  String get aiNoText;

  /// No description provided for @aiUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'API key invalid or missing.'**
  String get aiUnauthorized;

  /// No description provided for @aiForbidden.
  ///
  /// In en, this message translates to:
  /// **'No access to this model or feature.'**
  String get aiForbidden;

  /// No description provided for @aiNotFound.
  ///
  /// In en, this message translates to:
  /// **'Model or address not found – check the settings.'**
  String get aiNotFound;

  /// No description provided for @aiRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Rate limit reached or credit used up.'**
  String get aiRateLimited;

  /// No description provided for @aiServerError.
  ///
  /// In en, this message translates to:
  /// **'The server reported an error ({status}).'**
  String aiServerError(int status);

  /// No description provided for @aiRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Request failed ({status}).'**
  String aiRequestFailed(int status);

  /// No description provided for @previewFailed.
  ///
  /// In en, this message translates to:
  /// **'Preview failed: {error}'**
  String previewFailed(String error);

  /// No description provided for @savingPage.
  ///
  /// In en, this message translates to:
  /// **'Saving page …'**
  String get savingPage;

  /// No description provided for @editPage.
  ///
  /// In en, this message translates to:
  /// **'Edit page'**
  String get editPage;

  /// No description provided for @rotateLeft.
  ///
  /// In en, this message translates to:
  /// **'Rotate left'**
  String get rotateLeft;

  /// No description provided for @rotateRight.
  ///
  /// In en, this message translates to:
  /// **'Rotate right'**
  String get rotateRight;

  /// No description provided for @insertSignature.
  ///
  /// In en, this message translates to:
  /// **'Insert signature'**
  String get insertSignature;

  /// No description provided for @deleteSignature.
  ///
  /// In en, this message translates to:
  /// **'Delete signature'**
  String get deleteSignature;

  /// No description provided for @newSignature.
  ///
  /// In en, this message translates to:
  /// **'New signature'**
  String get newSignature;

  /// No description provided for @removeSignaturesFromPage.
  ///
  /// In en, this message translates to:
  /// **'Remove signatures from this page'**
  String get removeSignaturesFromPage;

  /// No description provided for @removing.
  ///
  /// In en, this message translates to:
  /// **'Removing …'**
  String get removing;

  /// No description provided for @deletePageTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete page?'**
  String get deletePageTitle;

  /// No description provided for @deletePageMessage.
  ///
  /// In en, this message translates to:
  /// **'The page will be permanently removed.'**
  String get deletePageMessage;

  /// No description provided for @pageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String pageOf(int current, int total);

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @crop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get crop;

  /// No description provided for @sign.
  ///
  /// In en, this message translates to:
  /// **'Sign'**
  String get sign;

  /// No description provided for @recognizeTextAction.
  ///
  /// In en, this message translates to:
  /// **'Recognize text'**
  String get recognizeTextAction;

  /// No description provided for @sharePage.
  ///
  /// In en, this message translates to:
  /// **'Share page'**
  String get sharePage;

  /// No description provided for @noCameraFound.
  ///
  /// In en, this message translates to:
  /// **'No camera found.'**
  String get noCameraFound;

  /// No description provided for @cameraAccessDenied.
  ///
  /// In en, this message translates to:
  /// **'No access to the camera. Please allow it in the system settings.'**
  String get cameraAccessDenied;

  /// No description provided for @cameraError.
  ///
  /// In en, this message translates to:
  /// **'Camera error: {error}'**
  String cameraError(String error);

  /// No description provided for @maxPagesLimit.
  ///
  /// In en, this message translates to:
  /// **'At most {count} pages.'**
  String maxPagesLimit(int count);

  /// No description provided for @captureFailed.
  ///
  /// In en, this message translates to:
  /// **'Capture failed: {error}'**
  String captureFailed(String error);

  /// No description provided for @duplicateSkipped.
  ///
  /// In en, this message translates to:
  /// **'Duplicate – matches page {page}, skipped.'**
  String duplicateSkipped(int page);

  /// No description provided for @keep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get keep;

  /// No description provided for @removePageTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove page {page}?'**
  String removePageTitle(int page);

  /// No description provided for @captureDiscardedMessage.
  ///
  /// In en, this message translates to:
  /// **'The capture will be discarded.'**
  String get captureDiscardedMessage;

  /// No description provided for @evaluatingPages.
  ///
  /// In en, this message translates to:
  /// **'Processing pages …'**
  String get evaluatingPages;

  /// No description provided for @cancelScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel scan?'**
  String get cancelScanTitle;

  /// No description provided for @capturedPagesDiscarded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 captured page will be discarded.} other{{count} captured pages will be discarded.}}'**
  String capturedPagesDiscarded(int count);

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @torchUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Light not available.'**
  String get torchUnavailable;

  /// No description provided for @maxPagesReached.
  ///
  /// In en, this message translates to:
  /// **'Maximum number of pages reached'**
  String get maxPagesReached;

  /// No description provided for @holdPageInView.
  ///
  /// In en, this message translates to:
  /// **'Hold the page in view'**
  String get holdPageInView;

  /// No description provided for @holdNextPageInView.
  ///
  /// In en, this message translates to:
  /// **'Hold the next page in view'**
  String get holdNextPageInView;

  /// No description provided for @capturedNextPage.
  ///
  /// In en, this message translates to:
  /// **'Captured ✓  Next page'**
  String get capturedNextPage;

  /// No description provided for @pageAlreadyScanned.
  ///
  /// In en, this message translates to:
  /// **'Page {page} is already scanned'**
  String pageAlreadyScanned(int page);

  /// No description provided for @holdSteady.
  ///
  /// In en, this message translates to:
  /// **'Hold steady …'**
  String get holdSteady;

  /// No description provided for @pressShutter.
  ///
  /// In en, this message translates to:
  /// **'Press the shutter'**
  String get pressShutter;

  /// No description provided for @torchOff.
  ///
  /// In en, this message translates to:
  /// **'Light off'**
  String get torchOff;

  /// No description provided for @torchOn.
  ///
  /// In en, this message translates to:
  /// **'Light on'**
  String get torchOn;

  /// No description provided for @liveScanHint.
  ///
  /// In en, this message translates to:
  /// **'Put the sheet on a dark surface or hold it in front of one.\nCapture happens automatically.'**
  String get liveScanHint;

  /// No description provided for @autoCapture.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get autoCapture;

  /// No description provided for @doneWithCount.
  ///
  /// In en, this message translates to:
  /// **'Done ({count})'**
  String doneWithCount(int count);

  /// No description provided for @imageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the image: {error}'**
  String imageLoadFailed(String error);

  /// No description provided for @cropTooSmall.
  ///
  /// In en, this message translates to:
  /// **'The selection is too small.'**
  String get cropTooSmall;

  /// No description provided for @croppingPage.
  ///
  /// In en, this message translates to:
  /// **'Cropping page …'**
  String get croppingPage;

  /// No description provided for @wholeImage.
  ///
  /// In en, this message translates to:
  /// **'Whole image'**
  String get wholeImage;

  /// No description provided for @signFirst.
  ///
  /// In en, this message translates to:
  /// **'Please sign first.'**
  String get signFirst;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @inkColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get inkColor;

  /// No description provided for @signInWhiteArea.
  ///
  /// In en, this message translates to:
  /// **'Sign in the white area'**
  String get signInWhiteArea;

  /// No description provided for @insertingSignature.
  ///
  /// In en, this message translates to:
  /// **'Inserting signature …'**
  String get insertingSignature;

  /// No description provided for @placeSignature.
  ///
  /// In en, this message translates to:
  /// **'Place signature'**
  String get placeSignature;

  /// No description provided for @insert.
  ///
  /// In en, this message translates to:
  /// **'Insert'**
  String get insert;

  /// No description provided for @size.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get size;

  /// No description provided for @todayAt.
  ///
  /// In en, this message translates to:
  /// **'Today, {time}'**
  String todayAt(String time);

  /// No description provided for @yesterdayAt.
  ///
  /// In en, this message translates to:
  /// **'Yesterday, {time}'**
  String yesterdayAt(String time);

  /// No description provided for @pageCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String pageCount(int count);

  /// No description provided for @foldersSection.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get foldersSection;

  /// No description provided for @documentsSection.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get documentsSection;

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @reorderHint.
  ///
  /// In en, this message translates to:
  /// **'Long-press and drag to reorder'**
  String get reorderHint;

  /// No description provided for @shareSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Share “{name}”'**
  String shareSheetTitle(String name);

  /// No description provided for @aboutSection.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutSection;

  /// No description provided for @recentSection.
  ///
  /// In en, this message translates to:
  /// **'Recently edited'**
  String get recentSection;

  /// No description provided for @allDocumentsSection.
  ///
  /// In en, this message translates to:
  /// **'All documents'**
  String get allDocumentsSection;

  /// No description provided for @idCardShort.
  ///
  /// In en, this message translates to:
  /// **'ID card'**
  String get idCardShort;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Scan. Enhance. Share.'**
  String get tagline;

  /// No description provided for @nameSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Name suggestion: {name}'**
  String nameSuggestion(String name);

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @suggestions.
  ///
  /// In en, this message translates to:
  /// **'Suggestions'**
  String get suggestions;

  /// No description provided for @lookingForSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Reading the text for suggestions …'**
  String get lookingForSuggestions;

  /// No description provided for @auto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get auto;

  /// No description provided for @autoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Automatically pick the best crop, orientation and filter'**
  String get autoTooltip;

  /// No description provided for @autoWorking.
  ///
  /// In en, this message translates to:
  /// **'Optimizing page …'**
  String get autoWorking;

  /// No description provided for @autoAllPages.
  ///
  /// In en, this message translates to:
  /// **'Auto-enhance all pages'**
  String get autoAllPages;

  /// No description provided for @autoAllWorking.
  ///
  /// In en, this message translates to:
  /// **'Optimizing {count, plural, =1{1 page} other{{count} pages}} …'**
  String autoAllWorking(int count);

  /// No description provided for @autoCropped.
  ///
  /// In en, this message translates to:
  /// **'page cropped'**
  String get autoCropped;

  /// No description provided for @autoRotated.
  ///
  /// In en, this message translates to:
  /// **'rotated'**
  String get autoRotated;

  /// No description provided for @autoFilterChosen.
  ///
  /// In en, this message translates to:
  /// **'filter: {filter}'**
  String autoFilterChosen(String filter);

  /// No description provided for @autoAllDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page optimized} other{{count} pages optimized}}'**
  String autoAllDone(int count);

  /// No description provided for @factsTitle.
  ///
  /// In en, this message translates to:
  /// **'Details found'**
  String get factsTitle;

  /// No description provided for @factAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get factAmount;

  /// No description provided for @factDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get factDate;

  /// No description provided for @factIban.
  ///
  /// In en, this message translates to:
  /// **'IBAN'**
  String get factIban;

  /// No description provided for @factTracking.
  ///
  /// In en, this message translates to:
  /// **'Tracking number'**
  String get factTracking;

  /// No description provided for @factPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get factPhone;

  /// No description provided for @factEmail.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get factEmail;

  /// No description provided for @factUrl.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get factUrl;

  /// No description provided for @factAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get factAddress;

  /// No description provided for @factCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get factCall;

  /// No description provided for @factWriteMail.
  ///
  /// In en, this message translates to:
  /// **'Write email'**
  String get factWriteMail;

  /// No description provided for @factOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get factOpenLink;

  /// No description provided for @factOpenMap.
  ///
  /// In en, this message translates to:
  /// **'Show on map'**
  String get factOpenMap;

  /// No description provided for @factCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied: {value}'**
  String factCopied(String value);

  /// No description provided for @factOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'No app found to open this'**
  String get factOpenFailed;

  /// No description provided for @factPayment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get factPayment;

  /// No description provided for @factWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi'**
  String get factWifi;

  /// No description provided for @factContact.
  ///
  /// In en, this message translates to:
  /// **'Contact'**
  String get factContact;

  /// No description provided for @factCode.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get factCode;

  /// No description provided for @factFromCode.
  ///
  /// In en, this message translates to:
  /// **'from QR code/barcode'**
  String get factFromCode;

  /// No description provided for @fieldRecipient.
  ///
  /// In en, this message translates to:
  /// **'Recipient'**
  String get fieldRecipient;

  /// No description provided for @fieldReference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get fieldReference;

  /// No description provided for @fieldNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get fieldNetwork;

  /// No description provided for @fieldPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get fieldPassword;

  /// No description provided for @fieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get fieldName;

  /// No description provided for @fieldOrganization.
  ///
  /// In en, this message translates to:
  /// **'Organization'**
  String get fieldOrganization;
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
