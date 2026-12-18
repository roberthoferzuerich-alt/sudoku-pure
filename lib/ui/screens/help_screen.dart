import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Der Markdown-Text als String
    const String sudokuHelpText = """
# 🧩 Sudoku: So wird gespielt

Willkommen bei deinem werbefreien Sudoku! Hier erfährst du alles, was du wissen musst.

## 📜 Die Grundregeln
Das Ziel ist ein **9x9-Gitter** so mit den Zahlen von **1 bis 9** zu füllen, dass jede Zahl in diesen Bereichen genau **einmal** vorkommt:
* **In jeder horizontalen Zeile**
* **In jeder vertikalen Spalte**
* **In jedem 3x3-Block**

## 💡 Strategien
* **Ausschlussverfahren:** Wenn für eine Zelle nur noch eine Zahl übrig bleibt, muss sie dort hinein.
* **Notizen (Bleistift):** Nutze den Notiz-Modus bei Unsicherheit. Unsere App löscht Notizen automatisch, wenn du eine Zahl korrekt setzt!

## 🛠 Funktionen
* **Fehler-Limit:** Du hast maximal **3 Fehler**.
* **Wellen-Effekt:** Eine vollständig korrekte Zeile/Spalte/Block leuchtet dunkelblau auf.
* **Fortsetzen:** Dein Spielstand wird automatisch gespeichert.
""";

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Anleitung', style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: Markdown(
        data: sudokuHelpText,
        styleSheet: MarkdownStyleSheet(
          h1: TextStyle(
            color: Colors.blue.shade900,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
          h2: TextStyle(
            color: Colors.blue.shade700,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
          p: const TextStyle(fontSize: 16, color: Colors.black87, height: 1.5),
          listBullet: const TextStyle(color: Colors.blue, fontSize: 16),
        ),
      ),
    );
  }
}
