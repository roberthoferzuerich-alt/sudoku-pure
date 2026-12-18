import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/multi_game_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GameProvider>().refreshStats();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final multiProvider = context.watch<MultiGameProvider>();
    final s = provider.stats;

    return Scaffold(
      appBar: AppBar(title: const Text('Mein Profil & Statistik')),
      body: GridView.count(
        crossAxisCount: 2,
        padding: const EdgeInsets.all(20),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        children: [
          _buildStatCard('Klassik-Siege', '${s['wins']}', Icons.emoji_events),
          _buildStatCard(
            'Multi-Sudoku-Siege',
            '${multiProvider.multiWins}',
            Icons.grid_view_rounded,
          ),
          _buildStatCard('Gesamtpunkte', '${s['totalScore']}', Icons.star),
          _buildStatCard(
            'Bestzeit (Mittel)',
            _formatSeconds(s['bestTimeMittel']),
            Icons.timer,
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.blue.shade700, size: 30),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  String _formatSeconds(dynamic seconds) {
    if (seconds == null || seconds == 0) return '--:--';
    final int s = seconds as int;
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }
}
