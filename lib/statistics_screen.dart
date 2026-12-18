import 'package:flutter/material.dart';
import '../../services/database_service.dart';

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Deine Statistik',
          style: TextStyle(color: Colors.black),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: DatabaseService.instance.getGlobalStatistics(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text("Fehler: ${snapshot.error}"));
          } else if (!snapshot.hasData) {
            return const Center(child: Text("Keine Daten verfügbar"));
          }

          final data = snapshot.data!;
          final wins = data['wins'] as int;
          final score = data['totalScore'] as int;
          final bestTime = data['bestTimeMittel'] as int;

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildStatCard(
                  icon: Icons.emoji_events,
                  color: Colors.amber,
                  title: 'Gewonnene Spiele',
                  value: wins.toString(),
                ),
                const SizedBox(height: 16),
                _buildStatCard(
                  icon: Icons.score,
                  color: Colors.blue,
                  title: 'Gesamtpunktzahl',
                  value: score.toString(),
                ),
                const SizedBox(height: 16),
                _buildStatCard(
                  icon: Icons.timer,
                  color: Colors.green,
                  title: 'Bestzeit (Mittel)',
                  value: _formatTime(bestTime),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required Color color,
    required String title,
    required String value,
  }) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 30),
            ),
            const SizedBox(width: 20),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 16, color: Colors.grey),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(int seconds) {
    if (seconds == 0) return "--:--";
    final int min = seconds ~/ 60;
    final int sec = seconds % 60;
    return '${min.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }
}
