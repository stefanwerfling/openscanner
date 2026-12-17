# OpenScanner – Aufgaben

## Geplant
- [ ] **Optionale KI-Texterkennung für Handschrift** (z. B. Claude über die Anthropic-API)
  - Nur mit eigenem API-Schlüssel, den der Nutzer in den Einstellungen hinterlegt
  - Bild wird nur nach ausdrücklichem Tippen auf „KI-Erkennung“ gesendet
  - Standard bleibt komplett offline (ML Kit)
  - Hintergrund: ML Kit liest Handschrift trotz Linienentfernung nur teilweise
- [ ] PDF mit Passwort schützen
  - `pdf`-Paket hat nur die abstrakte Klasse `PdfEncryption`; AES-Verschlüsselung
    (PDF Standard Security Handler, z. B. AES-256/R6) muss selbst umgesetzt werden,
    z. B. mit `pointycastle`. Sicherheitskritisch → gründlich testen (qpdf/pdftotext).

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
