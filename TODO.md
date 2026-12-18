# OpenScanner – Tasks

## Planned
- [ ] Test the live scanner on the device (new edge detection; 3–4 pages,
  then page 1 again → duplicate warning) and adjust thresholds if needed
- [ ] iOS: German permission texts (`de.lproj/InfoPlist.strings`, needs to
  be added to the Xcode project)

- [ ] Backup/restore and auto-export (folder, WebDAV/Nextcloud)
- [ ] Shadow removal in the enhanced filter (check the current result first)
- [ ] Receive images/PDFs shared from other apps; import, merge and split PDFs
- [x] QR codes and barcodes on pages (payment codes, Wi-Fi, contacts, links)
- [ ] Book mode (split a double page), business card → contact, tags

## Done
- [x] Scanning with edge detection (ML Kit / VisionKit), gallery import
- [x] Document list with search and sorting
- [x] Reorder, rotate, delete pages
- [x] Filters: original, enhanced, grayscale, black & white
- [x] Export as PDF/JPG, sharing
- [x] Offline text recognition with multiple variants and line removal
- [x] Searchable PDF (invisible text layer, verified with pdftotext)
- [x] Recognized text is stored per page → full-text search
- [x] Re-crop a page later (4 corners, real perspective correction)
- [x] Everything above tested on a Samsung S21 Ultra (2026-12-17)
- [x] Folders (one level): create, rename, delete, move documents
- [x] Signature: draw, save, place on a page, remove
  (composited after the filter, kept when the filter changes)
- [x] ID card mode: front/back at original size (85.6 × 54 mm) on A4
  (layout measured in a test; scan with a real card still to be tested by the user)
- [x] Password-protected PDF: AES-256 (ISO 32000-2, R6) with pointycastle;
  verified with qpdf/pikepdf and poppler (wrong password rejected,
  image bit-identical, no plaintext left, also on the device)
- [x] Optional AI text recognition via OpenAI (or an OpenAI-compatible server):
  key in Android Keystore/iOS Keychain, consent before sending,
  result stored per page and searchable.
  Note: the Linux desktop build needs `libsecret-1-dev`.
- [x] Live scanner (own camera): live page detection (Hough edges,
  "paper" measure against hand/wood, subpixel refinement), automatic
  capture when the page is steady, waits for a page change, duplicate
  detection (image signature + recognized text) with a "Keep" option.
  Calibration: `dart run tool/detector_eval.dart`
- [x] Code, comments and commit messages in English
- [x] UI localized in English and German (follows the system language,
  falls back to English); tested on the device (2026-12-18)
- [x] Name suggestions from the recognized text (type, sender, date),
  offered after scanning and in the rename dialog
