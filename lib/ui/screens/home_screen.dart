import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/game_provider.dart';
import 'about_screen.dart';
import 'booklet_scanner_screen.dart';
import 'docs_screen.dart';
import 'game_screen.dart';
import 'multi_sudoku_setup_screen.dart';
import 'print_studio_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _selectedDifficulty = 'Mittel';

  void _open(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Sudoku Pure',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Einstellungen & Sudoku-Varianten',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _open(const SettingsScreen()),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              switch (value) {
                case 'manual':
                  _open(DocsScreen.manual());
                  break;
                case 'course':
                  _open(DocsScreen.course());
                  break;
                case 'profile':
                  _open(const ProfileScreen());
                  break;
                case 'about':
                  _open(const AboutScreen());
                  break;
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'course',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.school_outlined),
                  title: Text('Multi-Sudoku-Lehrgang'),
                ),
              ),
              PopupMenuItem(
                value: 'manual',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.menu_book_outlined),
                  title: Text('Benutzerhandbuch'),
                ),
              ),
              PopupMenuItem(
                value: 'profile',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.emoji_events_outlined),
                  title: Text('Statistik & Profil'),
                ),
              ),
              PopupMenuItem(
                value: 'about',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.info_outline),
                  title: Text('Über diese App'),
                ),
              ),
            ],
          ),
        ],
      ),
      drawer: _buildMainMenuDrawer(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          children: [
            Icon(Icons.grid_3x3_rounded, size: 68, color: Colors.blue.shade700),
            const SizedBox(height: 12),
            Text(
              'Schwierigkeit (9×9) wählen:',
              style: TextStyle(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: ['Einfach', 'Mittel', 'Schwer', 'Experte'].map((level) {
                final isSelected = _selectedDifficulty == level;
                return ChoiceChip(
                  label: Text(level),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _selectedDifficulty = level),
                  selectedColor: Colors.blue.shade700,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            _buildLargeButton(
              title: 'Fortsetzen (9×9)',
              icon: Icons.play_arrow_rounded,
              color: Colors.blue.shade700,
              onTap: () async {
                final gp = context.read<GameProvider>();
                await gp.loadExistingGame();
                if (!mounted) return;
                _open(const GameScreen());
              },
            ),
            const SizedBox(height: 12),
            _buildLargeButton(
              title: 'Neues Spiel (9×9)',
              icon: Icons.add_rounded,
              color: Colors.green.shade600,
              onTap: () async {
                final gp = context.read<GameProvider>();
                await gp.initNewGame(difficulty: _selectedDifficulty);
                if (!mounted) return;
                _open(const GameScreen());
              },
            ),
            const SizedBox(height: 24),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.25,
              children: [
                _buildMenuTile(
                  icon: Icons.tune_rounded,
                  color: Colors.blue.shade700,
                  title: 'Varianten',
                  subtitle: '4×4, 6×6, 12×12, 16×16, X',
                  onTap: () => _open(const SettingsScreen()),
                ),
                _buildMenuTile(
                  icon: Icons.grid_view_rounded,
                  color: Colors.indigo,
                  title: 'Multi-Sudoku',
                  subtitle: '1–8 Verschachtelungen',
                  onTap: () => _open(const MultiSudokuSetupScreen()),
                ),
                _buildMenuTile(
                  icon: Icons.print_rounded,
                  color: Colors.teal,
                  title: 'Druckstudio',
                  subtitle: 'A4, A5, Letter & Hefte',
                  onTap: () => _open(const PrintStudioScreen()),
                ),
                _buildMenuTile(
                  icon: Icons.camera_alt_rounded,
                  color: Colors.deepOrange,
                  title: 'Heft-Scanner',
                  subtitle: 'Foto drucken & Web-Export',
                  onTap: () => _open(const BookletScannerScreen()),
                ),
                _buildMenuTile(
                  icon: Icons.school_rounded,
                  color: Colors.purple,
                  title: 'Lehrgang',
                  subtitle: 'Multi-Sudoku Kurs (6 Lekt.)',
                  onTap: () => _open(DocsScreen.course()),
                ),
                _buildMenuTile(
                  icon: Icons.menu_book_rounded,
                  color: Colors.blueGrey,
                  title: 'Handbuch',
                  subtitle: 'Ausführliche Anleitung',
                  onTap: () => _open(DocsScreen.manual()),
                ),
                _buildMenuTile(
                  icon: Icons.emoji_events_rounded,
                  color: Colors.amber.shade800,
                  title: 'Statistik',
                  subtitle: 'Siege, Punkte & Bestzeit',
                  onTap: () => _open(const ProfileScreen()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainMenuDrawer() {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(color: Colors.blue.shade800),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Icon(Icons.grid_3x3_rounded, color: Colors.white, size: 42),
                SizedBox(height: 8),
                Text(
                  'Sudoku Pure',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Klassisch · Multi-Sudoku · Heft & Web',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.home_outlined),
            title: const Text('Start'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.tune_outlined),
            title: const Text('Einstellungen & Varianten (4×4–16×16)'),
            onTap: () {
              Navigator.pop(context);
              _open(const SettingsScreen());
            },
          ),
          ListTile(
            leading: const Icon(Icons.grid_view_rounded),
            title: const Text('Multi-Sudoku (Schieberegler)'),
            onTap: () {
              Navigator.pop(context);
              _open(const MultiSudokuSetupScreen());
            },
          ),
          ListTile(
            leading: const Icon(Icons.print_outlined),
            title: const Text('Druckstudio & Rätselhefte'),
            onTap: () {
              Navigator.pop(context);
              _open(const PrintStudioScreen());
            },
          ),
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('Heft-Scanner, Fotodruck & Web-Export'),
            onTap: () {
              Navigator.pop(context);
              _open(const BookletScannerScreen());
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.school_outlined),
            title: const Text('Multi-Sudoku-Lehrgang'),
            onTap: () {
              Navigator.pop(context);
              _open(DocsScreen.course());
            },
          ),
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Benutzerhandbuch'),
            onTap: () {
              Navigator.pop(context);
              _open(DocsScreen.manual());
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.emoji_events_outlined),
            title: const Text('Statistik & Profil'),
            onTap: () {
              Navigator.pop(context);
              _open(const ProfileScreen());
            },
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Über diese App'),
            onTap: () {
              Navigator.pop(context);
              _open(const AboutScreen());
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMenuTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 30),
              const SizedBox(height: 6),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLargeButton({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 26, color: Colors.white),
        label: Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 3,
        ),
      ),
    );
  }
}
