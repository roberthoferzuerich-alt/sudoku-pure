import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/variant_sudoku_engine.dart';
import 'variant_game_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _kSize = 'sudoku_pure_var_size';
  static const _kVariant = 'sudoku_pure_var_rule';
  static const _kMaxErrors = 'sudoku_pure_var_errors';
  static const _kHighlight = 'sudoku_pure_var_hl';
  static const _kTimer = 'sudoku_pure_var_timer';

  int _gridSize = 9;
  String _variant = 'classic';
  String _difficulty = 'Mittel';
  int _maxErrors = 3;
  bool _highlightErrors = true;
  bool _showTimer = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _gridSize = p.getInt(_kSize) ?? 9;
      _variant = p.getString(_kVariant) ?? 'classic';
      _maxErrors = p.getInt(_kMaxErrors) ?? 3;
      _highlightErrors = p.getBool(_kHighlight) ?? true;
      _showTimer = p.getBool(_kTimer) ?? true;
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kSize, _gridSize);
    await p.setString(_kVariant, _variant);
    await p.setInt(_kMaxErrors, _maxErrors);
    await p.setBool(_kHighlight, _highlightErrors);
    await p.setBool(_kTimer, _showTimer);
  }

  @override
  Widget build(BuildContext context) {
    final cfg = VariantSudokuEngine.sizeConfigs[_gridSize]!;

    return Scaffold(
      appBar: AppBar(title: const Text('⚙️ Einstellungen & Varianten')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '1. Gittergröße wählen:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: const [4, 6, 9, 12, 16].map((sz) {
                return ChoiceChip(
                  label: Text('$sz×$sz'),
                  selected: _gridSize == sz,
                  onSelected: (_) {
                    setState(() {
                      _gridSize = sz;
                      if (_variant == 'hyper' && sz != 9) _variant = 'classic';
                      if (_variant == 'diagonal' && sz >= 12) {
                        _variant = 'classic';
                      }
                    });
                    _save();
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 4),
            Text(
              '${cfg.label} · Zeichen: ${cfg.symbols.join(', ')}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 20),
            const Text(
              '2. Regel-Variante:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Klassisch'),
                  selected: _variant == 'classic',
                  onSelected: (_) {
                    setState(() => _variant = 'classic');
                    _save();
                  },
                ),
                ChoiceChip(
                  label: const Text('✕ Diagonal (Sudoku-X)'),
                  selected: _variant == 'diagonal',
                  onSelected: _gridSize >= 12
                      ? null
                      : (_) {
                          setState(() => _variant = 'diagonal');
                          _save();
                        },
                ),
                ChoiceChip(
                  label: const Text('⊞ Hyper (Windoku)'),
                  selected: _variant == 'hyper',
                  onSelected: _gridSize != 9
                      ? null
                      : (_) {
                          setState(() => _variant = 'hyper');
                          _save();
                        },
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Text(
              '3. Schwierigkeit:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: ['Einfach', 'Mittel', 'Schwer', 'Experte'].map((d) {
                return ChoiceChip(
                  label: Text(d),
                  selected: _difficulty == d,
                  onSelected: (_) => setState(() => _difficulty = d),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            const Text(
              '4. Fehler-Limit:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: const [
                (3, '3 Fehler'),
                (5, '5 Fehler'),
                (0, '∞ Unbegrenzt'),
              ].map((item) {
                return ChoiceChip(
                  label: Text(item.$2),
                  selected: _maxErrors == item.$1,
                  onSelected: (_) {
                    setState(() => _maxErrors = item.$1);
                    _save();
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              title: const Text('Fehler sofort rot markieren'),
              value: _highlightErrors,
              onChanged: (v) {
                setState(() => _highlightErrors = v);
                _save();
              },
            ),
            SwitchListTile(
              title: const Text('Spielzeit (Timer) anzeigen'),
              value: _showTimer,
              onChanged: (v) {
                setState(() => _showTimer = v);
                _save();
              },
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => VariantGameScreen(
                      gridSize: _gridSize,
                      variant: _variant,
                      difficulty: _difficulty,
                      maxErrors: _maxErrors,
                      highlightErrors: _highlightErrors,
                      showTimer: _showTimer,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.play_arrow, color: Colors.white),
              label: Text(
                '$_gridSize×$_gridSize starten',
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade600,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
