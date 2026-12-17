# OpenScanner – Aufgaben

## Geplant
- [ ] Live-Scanner auf dem Gerät testen (neue Kantenerkennung; 3–4 Seiten,
  dann Seite 1 erneut → Duplikatwarnung) und Schwellen ggf. nachjustieren

## Erledigt
- [x] Scannen mit Kantenerkennung (ML Kit / VisionKit), Galerie-Import
- [x] Dokumentenliste mit Suche und Sortierung
- [x] Seiten sortieren, drehen, löschen
- [x] Filter: Original, Verbessert, Graustufen, Schwarzweiß
- [x] Export als PDF/JPG, Teilen
- [x] Texterkennung offline mit Mehrfach-Varianten und Linienentfernung
- [x] Durchsuchbares PDF (unsichtbare Textebene, geprüft mit pdftotext)
- [x] Erkannter Text wird pro Seite gespeichert → Volltextsuche
- [x] Seite nachträglich zuschneiden (4 Ecken, echte Perspektivkorrektur)
- [x] Alles oben auf dem Samsung S21 Ultra getestet (17.12.2026)
- [x] Ordner (eine Ebene): anlegen, umbenennen, löschen, Dokumente verschieben
- [x] Unterschrift: zeichnen, speichern, auf Seite platzieren, entfernen
  (wird nach dem Filter eingerechnet, bleibt bei Filterwechsel erhalten)
- [x] Ausweis-Modus: Vorder-/Rückseite in Originalgröße (85,6 × 54 mm) auf A4
  (Montage per Test vermessen; Scan mit echter Karte noch vom Nutzer zu testen)
- [x] PDF mit Passwort: AES-256 (ISO 32000-2, R6) mit pointycastle;
  geprüft mit qpdf/pikepdf und poppler (falsches Passwort abgelehnt,
  Bild bitgenau, keine Klartext-Reste, auch auf dem Gerät)
- [x] Optionale KI-Texterkennung über OpenAI (oder OpenAI-kompatiblen Server):
  Schlüssel im Android-Keystore/iOS-Schlüsselbund, Zustimmung vor dem Senden,
  Ergebnis pro Seite gespeichert und durchsuchbar.
  Hinweis: Linux-Desktop-Build braucht `libsecret-1-dev`.
- [x] Live-Scanner (eigene Kamera): Seitenerkennung live (Hough-Kanten,
  „Papier“-Maß gegen Hand/Holz, Subpixel-Verfeinerung), automatische
  Aufnahme bei ruhiger Seite, wartet auf Seitenwechsel, Duplikaterkennung
  (Bildsignatur + erkannter Text) mit „Behalten“-Option.
  Kalibrierung: `dart run tool/detector_eval.dart`
