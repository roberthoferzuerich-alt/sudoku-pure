# 📖 Sudoku Pure – Ausführliches Benutzerhandbuch

Willkommen beim offiziellen Benutzerhandbuch für **Sudoku Pure** (Web-App & Flutter-App). Diese Anleitung erklärt alle Funktionen von der ersten Ziffer bis zum eigenen Multi-Sudoku-Rätselheft und dem nahtlosen Foto- & Web-Export.

---

## 1. Übersicht & Hauptmenü

Über das Hauptmenü erreichst du jederzeit alle Bereiche der App:

| Menüpunkt | Funktion |
| :--- | :--- |
| **Start** | Klassisches 9×9-Sudoku starten oder ein gespeichertes Spiel fortsetzen |
| **Multi-Sudoku** | Verschachtelte Sudokus (2 bis 9 Gitter) per Schieberegler konfigurieren & spielen |
| **Heft-Scanner** | Gedruckte Rätsel per QR-Code oder Kamera/Foto (OCR) einscannen, drucken oder exportieren |
| **Druckstudio** | Einzelblätter & komplette Rätselhefte in A4, A5 oder US Letter als Druck/PDF erzeugen |
| **Lehrgang** | 6-teiliger Multi-Sudoku-Lehrgang vom Zwilling bis zum Mega-Samurai |
| **Handbuch** | Dieses vollständige Nachschlagewerk |
| **Statistik** | Siege, Multi-Sudoku-Abschlüsse, Gesamtpunkte und Bestzeiten |

---

## 2. Klassisches 9×9-Sudoku spielen

### Schwierigkeitsgrade
- **Einfach:** ca. 30 freie Felder – ideal zum Aufwärmen.
- **Mittel:** ca. 45 freie Felder – ausgewogene Logikrätsel.
- **Schwer:** ca. 55 freie Felder – anspruchsvolle Kombinationen.

### Spieloberfläche & Werkzeuge
- **Fehlerzähler:** Im klassischen Modus hast du maximal **3 Fehler** (im Multi-Sudoku **5 Fehler**). Falsche Eingaben werden sofort rot markiert.
- **Undo (Rückgängig):** Macht bis zu **20 Schritte** einzeln rückgängig.
- **Notiz-Modus (Bleistift):** Trage mögliche Kandidaten klein in eine Zelle ein. Sobald du eine Zahl korrekt setzt, löscht die App automatisch alle ungültigen Notizen in derselben Zeile, Spalte und demselben 3×3-Block.
- **Auto-Notizen:** Berechnet und füllt auf Knopfdruck alle logisch zulässigen Kandidaten für sämtliche leeren Felder ein.
- **Tipp:** Füllt das aktuell markierte Feld (oder das nächste freie Feld) mit der korrekten Lösung.
- **Restzähler (Zahlenleiste 1–9):** Zeigt unter jeder Ziffer an, wie oft sie noch fehlt. Sobald alle Vorkommen korrekt stehen, erscheint ein grünes **✔**.
- **Wellen-Animation & Konfetti:** Fertige Zeilen, Spalten oder 3×3-Blöcke leuchten in einer blauen Welle auf; beim vollständigen Lösen feiert die App mit Konfetti.

### Punkteberechnung
Deine Punktzahl berechnet sich dynamisch aus:
- **Basis:** 50 Punkte pro korrekt gesetztem Feld
- **Schwierigkeits-Faktor:** Einfach ×1,0 · Mittel ×1,5 · Schwer ×2,5 (im Multi-Sudoku zusätzlich Bonus pro Verschachtelung)
- **Zeitbonus:** Bis zu 500 Zusatzpunkte bei zügigem Lösen
- **Fehlerabzug:** −100 Punkte pro Fehler

### Tastatursteuerung (Web / Desktop)
- **Pfeiltasten:** Zwischen Zellen navigieren
- **1 – 9:** Ziffer setzen (oder im Notiz-Modus ein-/ausschalten)
- **0 / Entf / Backspace:** Zelle leeren
- **N:** Notiz-Modus umschalten
- **Strg + Z:** Rückgängig

---

## 3. Multi-Sudoku & Verschachtelungs-Schieberegler

Im Bereich **Multi-Sudoku** wählst du über den **Schieberegler (Stufe 1 bis 8)** genau aus, wie viele 3×3-Überlappungen (Verschachtelungen) dein Rätsel haben soll:

1. **Stufe 1 – Zwilling (Gattai-2):** 2 Sudokus, 1 Überlappung (15×15)
2. **Stufe 2 – 3er-Diagonale (Gattai-3):** 3 Sudokus, 2 Überlappungen (21×21)
3. **Stufe 3 – 4er-Kleeblatt (Gattai-4):** 4 Sudokus, 3 Überlappungen (21×21)
4. **Stufe 4 – Klassischer Samurai:** 5 Sudokus, 4 Überlappungen (21×21)
5. **Stufe 5 – Erweiterter Samurai:** 6 Sudokus, 5 Überlappungen (27×27)
6. **Stufe 6 – Samurai-Diagonale:** 7 Sudokus, 6 Überlappungen (33×33)
7. **Stufe 7 – Samurai-Stern:** 8 Sudokus, 7 Überlappungen (33×33)
8. **Stufe 8 – Mega-Samurai (9er-Kreuz):** 9 Sudokus, 8 Überlappungen (33×33)

> **Tipp:** Gemeinsame 3×3-Überlappungsblöcke sind **hellblau** hinterlegt. Bei großen Multi-Sudokus kannst du über **➕ / ➖** (oder Pinch-to-Zoom in der Flutter-App) bequem hinein- und herauszoomen.

---

## 4. Druckstudio & Multi-Sudoku-Hefte

Im **Druckstudio** erstellst du druckfertige Einzelblätter oder komplette Rätselhefte als Druck oder PDF:

- **Rätsel-Quelle:** Aktuelles laufendes Spiel, neue klassische 9×9-Sudokus oder ein neues Multi-Sudoku-Heft mit frei wählbarer Verschachtelungsstufe.
- **Papierformate:**
  - **A4 Hochformat** (210 × 297 mm) – Standard für Ordner & Einzelblätter
  - **A4 Querformat** (297 × 210 mm) – ideal für 2 Rätsel nebeneinander
  - **A5 Heftformat** (148 × 210 mm) – kompaktes Taschenheft
  - **US Letter** (216 × 279 mm)
- **Rätsel pro Seite:** `1` (Großdruck), `2` oder `4` pro Seite.
- **Heft-Optionen:**
  - **QR-Code pro Rätsel:** Druckt neben jedes leere Rätsel einen kompakten `SP1|...`-QR-Code. Damit kann das Rätsel später in Sekunden digitalisiert werden.
  - **Deckblatt:** Fügt eine saubere Titelseite mit Datum, Umfang und Scan-Hinweis hinzu.
  - **Lösungsseiten:** Hängt am Ende des Hefts kompakte Kontrolllösungen an.

---

## 5. Heft-Scanner, Foto-Druck & Web-App-Export

### A) QR-Code-Scan (für selbst gedruckte Hefte)
1. Öffne **Heft-Scanner → QR-Code Scan**.
2. Starte die Kamera (oder lade ein Foto der Heftseite hoch).
3. Sobald der QR-Code erkannt wird, berechnet die App automatisch die Lösung und startet das leere Sudoku/Multi-Sudoku direkt spielbar.

### B) Foto- / Papierheft-Scanner (für beliebige gedruckte Hefte)
1. Wähle im Reiter **Foto / Raster-Scan** über den Schieberegler die passende Form (9×9 oder Multi-Sudoku Stufe 1–8).
2. Fotografiere das leere Rätsel möglichst gerade von oben bei gutem Licht (oder wähle ein Foto aus der Galerie).
3. Passe bei Bedarf den Zuschnitt an und starte die automatische Ziffernerkennung (OCR) – oder trage/korrigiere einzelne Ziffern direkt im **interaktiven Editor**.
4. Tippe auf **Lösbarkeit prüfen** und anschließend auf **Gescanntes Rätsel spielen**.

### C) Foto aus einem Heft direkt drucken (Flutter-App)
In der Flutter-App kannst du ein fotografiertes oder aus der Galerie gewähltes Heft-Rätsel **direkt als sauberes PDF/Druckblatt** ausgeben (Format A4, A5 oder Letter wählbar) – perfekt, um ein Rätsel aus einem gebundenen Heft mehrfach oder größer auszudrucken!

### D) Export aus der Flutter-App in die Web-App
Jedes gescannte, eingegebene oder gespielte Rätsel lässt sich aus der Flutter-App mit einem Klick in die **Sudoku Pure Web-App** übertragen:
- **Direktlink öffnen (`?import=SP1|...`):** Öffnet die Web-App im Browser und lädt das Rätsel sofort automatisch.
- **QR-Code anzeigen:** Zeigt den QR-Code auf dem Handy an – einfach mit dem Laptop/Web-App-Scanner abfotografieren.
- **Code kopieren:** Kopiert den kompakten `SP1|...`-Code in die Zwischenablage (einfügbar im Web-App-Scanner unter „Code direkt einfügen“).

---

## 6. Häufige Fragen (FAQ)

- **Geht mein Spielstand verloren, wenn ich die App schließe?**
  Nein. Klassische Spiele und Multi-Sudokus werden laufend automatisch lokal gespeichert und können getrennt voneinander fortgesetzt werden.
- **Warum zeigt der Scanner beim Prüfen einen Widerspruch an?**
  Meist wurde eine Ziffer beim Fotografieren verwechselt (z. B. `1` und `7` oder `3` und `8`). Klicke einfach im Korrektur-Editor auf das betroffene Feld und überschreibe die Zahl.
- **Funktioniert die App ohne Internet?**
  Klassisches Sudoku, Multi-Sudoku, Spielstände, Statistik und PDF-Druck funktionieren vollständig lokal. Lediglich für das erstmalige Laden der Web-OCR-Bibliothek wird im Browser eine Verbindung benötigt.
