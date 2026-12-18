import 'package:flutter/material.dart';
//import 'package:url_launcher/url_launcher.dart'; // Optional für Links

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Über die App',
          style: TextStyle(color: Colors.black),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 40),
            // App-Logo oder Icon-Platzhalter
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                Icons.grid_3x3,
                size: 60,
                color: Colors.blue.shade700,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Sudoku Pure',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const Text('Version 1.0.0', style: TextStyle(color: Colors.grey)),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 40, vertical: 20),
              child: Divider(),
            ),

            // Deine Angaben
            _buildInfoTile(
              Icons.person_outline,
              'Entwickler',
              'Robert Hofer, Zürich / In Zusammenarbeit mit Gemini, meinem KI-Copiloten, der nie müde wurde, Sudoku-Rätsel zu lösen und Konfetti zu werfen.',
            ),
            _buildInfoTile(
              Icons.email_outlined,
              'Kontakt',
              'robert.hofer.zuerich@bluewin.ch',
            ),
            _buildInfoTile(
              Icons.code_outlined,
              'Technologie',
              'Flutter & Dart',
            ),
            _buildInfoTile(
              Icons.favorite_border,
              'Mission',
              'Werbefreies Spielvergnügen',
            ),

            const SizedBox(height: 40),

            // Disclaimer / Rechtliches
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Diese App wurde mit dem Ziel entwickelt, ein sauberes und fokussiertes Sudoku-Erlebnis ohne störende Werbung zu bieten.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),

            const SizedBox(height: 60),
            const Text(
              '© 2026 Alle Rechte vorbehalten.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoTile(IconData icon, String title, String subtitle) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue.shade700),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle),
      contentPadding: const EdgeInsets.symmetric(horizontal: 30, vertical: 5),
    );
  }
}
