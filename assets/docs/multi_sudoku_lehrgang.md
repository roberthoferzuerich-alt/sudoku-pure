# 🎓 Multi-Sudoku-Lehrgang – Vom Zwilling zum Mega-Samurai

Willkommen im strukturierten **Multi-Sudoku-Lehrgang**! Wenn du klassisches 9×9-Sudoku kennst, aber bei verschachtelten Samurai- oder Gattai-Sudokus bisher nicht wusstest, wo du anfangen sollst, führt dich dieser Kurs in **6 praxisnahen Lektionen** sicher zum Ziel.

---

## Lektion 1: Anatomie eines Multi-Sudokus

Ein Multi-Sudoku besteht aus **mehreren klassischen 9×9-Sudokus**, die sich gemeinsame **3×3-Eckblöcke** teilen. Diese geteilten Blöcke nennt man **Überlappungen** oder **Brückenblöcke** (in unserer App hellblau markiert).

### Die wichtigste Grundregel
- **Innerhalb jedes einzelnen 9×9-Gitters** gelten die normalen Sudoku-Regeln (1–9 in jeder Zeile, Spalte und jedem 3×3-Block).
- **Zeilen und Spalten laufen NICHT** über die Grenzen eines 9×9-Gitters hinaus! Eine Zeile endet immer nach 9 Feldern ihres eigenen Sudokus.
- **Nur im gemeinsamen 3×3-Brückenblock** gelten die Regeln **beider** angrenzender Sudokus gleichzeitig.

> **Merksatz:** Ein Brückenblock ist die einzige Verbindung zwischen zwei Gittern – jede dort gefundene Zahl hilft sofort in **beiden** Sudokus!

---

## Lektion 2: Die goldene Regel – Außen beginnen, nach innen arbeiten

Viele Einsteiger versuchen zuerst, das mittlere Sudoku (z. B. beim 5er-Samurai) zu lösen, und bleiben sofort stecken. Das hat einen mathematischen Grund:
- Das **Zentral-Sudoku** hat meistens deutlich **weniger Vorgaben**, weil es seine Hinweise erst durch die 4 Eck-Sudokus erhält.
- Die **äußeren Sudokus** sind dagegen fast immer eigenständig weitgehend anlösbar.

### Dein optimaler Ablauf
1. Suche das äußere Sudoku mit den **meisten vorgegebenen Ziffern**.
2. Löse dort alle offensichtlichen **Single-Kandidaten** (Hidden Singles & Naked Singles).
3. Sobald sich der gemeinsame **3×3-Brückenblock** füllt, wechsle in das nächste angrenzende Sudoku.
4. Wandere im Uhrzeigersinn um das Zentrum herum – erst wenn mindestens 2–3 Brückenblöcke gut gefüllt sind, löst sich das Zentrum oft fast wie von selbst!

---

## Lektion 3: Die Brücken-Technik (Ziffern-Transfer)

Die Brücken-Technik ist das wichtigste Werkzeug im Multi-Sudoku.

### Beispiel: Zwilling (Stufe 1 – 2 Sudokus)
Stell dir vor, im **oberen linken Sudoku** fehlt die Ziffer `7` nur noch in der untersten 3×3-Ecke (dem Brückenblock). Du weißt vielleicht noch nicht genau, in *welchem* der 9 Felder des Brückenblocks die `7` steht – aber du siehst im **unteren rechten Sudoku**, dass zwei der drei Zeilen dieses Brückenblocks bereits eine `7` enthalten!

- **Ergebnis:** Durch Kombination beider Gitter bleibt im Brückenblock nur noch **eine einzige Zelle** für die `7` übrig!
- **Praxis-Tipp:** Nutze in unserer App den **Notiz-Modus (✏️)** besonders intensiv in den hellblauen Brückenblöcken.

---

## Lektion 4: Kreuz-Ausschluss & Doppel-Sperren (Pointing Pairs)

Fortgeschrittene Multi-Sudokus verlangen oft, dass du Kandidaten **indirekt** über eine Brücke weitergibst:

1. **Pointing Pair im Brückenblock:**
   Wenn im linken Sudoku eine `4` im Brückenblock nur noch in der **obersten Zeile** des Blocks stehen kann, dann ist die `4` für die gesamte restliche oberste Zeile **beider** Sudokus gesperrt!
2. **Doppel-Elimination (Kreuz-Sperre):**
   Prüfe bei jedem leeren Feld im Brückenblock zuerst die **Zeilen/Spalten aus Sudoku A** und direkt danach die **Zeilen/Spalten aus Sudoku B**. Da eine Brückenzelle statt 20 Nachbarn insgesamt **32 Nachbarfelder** (Peers) besitzt, schrumpft die Anzahl möglicher Ziffern dort extrem schnell!
3. **Auto-Notizen als Lernhilfe:**
   Schalte im Lehrgang ruhig einmal **Auto-Notizen (✨)** ein – du siehst sofort, wie stark die Brückenblöcke durch beide Gitter eingeschränkt werden.

---

## Lektion 5: Taktik-Plan für den Klassischen Samurai (Stufe 4)

Der klassische **5er-Samurai** (Schieberegler auf **Stufe 4**) besteht aus 1 Zentrum + 4 Ecken:

1. **Runde 1 – Ecken anlösen:** Bearbeite alle 4 Eck-Sudokus nacheinander mit einfachen Ausschlüssen. Zwinge dich nicht, eine Ecke komplett zu lösen, wenn sie stockt – gehe einfach zur nächsten Ecke weiter.
2. **Runde 2 – Zentrum füttern:** Übertrage alle neuen Ziffern aus den 4 Brückenblöcken ins Zentrum. Oft lösen sich jetzt zentrale Linien und der mittlere 3×3-Block im Zentrum.
3. **Runde 3 – Rückkopplung:** Neue Ziffern aus dem Zentrum sperren wiederum Felder in den 4 Brückenblöcken – plötzlich lösen sich die zuvor blockierten Ecken auf!
4. **Finale:** Meist fällt im letzten Drittel ein Dominoeffekt über alle 5 Gitter.

---

## Lektion 6: Mega-Samurai (Stufen 5–8) meistern & Trainingsplan

Bei **6 bis 9 verschachtelten Sudokus** (Stufen 5–8) kommen äußere Flügel hinzu, die über eine zweite Brücken-Ebene mit den inneren Ecken verbunden sind.

### Erfolgsstrategie für große Verbünde
- **Von außen nach innen in Wellen:** Starte immer in den **äußersten Flügeln** (z. B. Nord-West-Flügel), arbeite dich in die inneren Ecken vor und löse erst zum Schluss das Zentrum.
- **Zoom nutzen:** Vergrößere deinen aktuellen Arbeitsbereich, damit du dich auf 1–2 Gitter konzentrieren kannst, ohne die Übersicht zu verlieren.
- **Papier & App kombinieren:** Drucke dir im **Druckstudio** ein A4-Großdruck-Heft mit QR-Codes aus. Wenn du auf Papier hängst, scanne den QR-Code in die App, prüfe deine Position oder nutze einen einzelnen Tipp!

### Empfohlener Trainingsplan
| Trainingsschritt | Empfohlene Einstellung | Lernziel |
| :--- | :--- | :--- |
| **Übung 1** | Stufe 1 (Zwilling) · Einfach | Brückenblock-Logik verinnerlichen |
| **Übung 2** | Stufe 2 (3er-Diagonale) · Mittel | Kettenreaktionen über 2 Brücken nutzen |
| **Übung 3** | Stufe 4 (Samurai) · Einfach → Mittel | Ecken-Zentrum-Rückkopplung meistern |
| **Übung 4** | Stufe 6–8 (Mega-Samurai) · Mittel/Schwer | Große Verbünde strukturiert von außen lösen |

**Viel Erfolg beim Training – du bist bereit für dein nächstes Multi-Sudoku!**
