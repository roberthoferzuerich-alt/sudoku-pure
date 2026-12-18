# ⊞ Sudoku Pure – Flutter & Web Multi-Sudoku Studio

**Sudoku Pure** ist ein werbefreies Sudoku- und Multi-Sudoku-Komplettpaket, bestehend aus einer **Flutter-App** (Android, iOS, Desktop) und einer eigenständigen **Web-App** (z. B. direkt hostbar auf einem Raspberry Pi unter `/var/www/sudoku-pure`).

🔗 **Repository:** https://github.com/roberthoferzuerich-alt/sudoku-pure

---

## ✨ Funktionen

### 🧩 Klassisches 9×9- & Multi-Sudoku
- **Klassisches 9×9-Sudoku** in 3 Schwierigkeitsgraden (*Einfach*, *Mittel*, *Schwer*) mit automatischer Spielstandsspeicherung, Notiz-Modus, Auto-Notizen, Undo (20 Schritte), Tipp, Restzähler, Wellen-Animation, Konfetti und Statistik.
- **Multi-Sudoku mit Verschachtelungs-Schieberegler:**
  - Stufenlos wählbar von **1 bis 8 Verschachtelungen** (2er-Zwilling bis 9er Mega-Samurai, bis 33×33 Raster)
  - **Heft-Variante 3×6** (2 Sudokus mit Doppelblock-Überlappung, 15×12 Raster)
  - Live-Vorschau, farblich markierte Überlappungsblöcke und Zoom-Unterstützung

### 🖨️ Druckstudio & Rätselhefte
- Druck- & PDF-Ausgabe in **A4 Hochformat**, **A4 Querformat**, **A5 Heftformat** und **US Letter**
- **1, 2 oder 4 Rätsel pro Seite**, optionales **Deckblatt**, **Lösungsseiten** am Heftende und **QR-Code pro leerem Rätsel**
- **Foto-Druck (Flutter):** Fotografierte Rätsel aus Papierheften direkt als sauberes PDF/Druckblatt ausgeben

### 📷 Heft-Scanner, PDF-Importer & App-Export
- **QR-Code-Scanner:** Gedruckte Rätsel per Kamera oder Foto sofort spielbar laden
- **Direkter PDF-Heft-Importer (Web-App):** e-Paper-PDFs lokal via `PDF.js` durchblättern, Gitter automatisch einrahmen und per Vektor-Text-Extraktion oder High-Res-OCR auslesen
- **Nahtloser Flutter ↔ Web-App Export:** 1-Klick-Import-URL (`?import=SP1|...`), QR-Code-Austausch und kompakter `SP1|...`-Code

### 📖 Benutzerhandbuch & Multi-Sudoku-Lehrgang
- Ausführliches **Benutzerhandbuch** ([benutzerhandbuch.md](assets/docs/benutzerhandbuch.md)) und 6-teiliger **Multi-Sudoku-Lehrgang** ([multi_sudoku_lehrgang.md](assets/docs/multi_sudoku_lehrgang.md)) mit direktem Übungsstart – in beiden Apps direkt über das Hauptmenü erreichbar.

---

## 📁 Projektstruktur

- `lib/` – Flutter-App (Dart)
- `web_app/` – Eigenständige Web-App (HTML5, CSS3, Vanilla JS)
- `assets/docs/` – Benutzerhandbuch & Multi-Sudoku-Lehrgang (Markdown)
- `test/` – Unit-Tests für Multi-Sudoku-Engine & QR-Codec

---

## 🚀 Schnellstart

### Web-App (z. B. Raspberry Pi unter `/var/www/sudoku-pure`)
```bash
git clone https://github.com/roberthoferzuerich-alt/sudoku-pure.git
sudo cp -r sudoku-pure/web_app/* /var/www/sudoku-pure/
```
Oder lokal starten:
```bash
npx serve web_app -l 8765
```

### Flutter-App
```bash
flutter pub get
flutter test
flutter run
```
