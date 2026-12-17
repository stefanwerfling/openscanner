# OpenScanner – Aufgaben

## Geplant
- [ ] **Optionale KI-Texterkennung für Handschrift** (z. B. Claude über die Anthropic-API)
  - Nur mit eigenem API-Schlüssel, den der Nutzer in den Einstellungen hinterlegt
  - Bild wird nur nach ausdrücklichem Tippen auf „KI-Erkennung“ gesendet
  - Standard bleibt komplett offline (ML Kit)
  - Hintergrund: ML Kit liest Handschrift trotz Linienentfernung nur teilweise
- [ ] Ordner für Dokumente
- [ ] Unterschrift einfügen
- [ ] PDF mit Passwort schützen
- [ ] Ausweis-Modus (Vorder- und Rückseite auf einer Seite)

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
