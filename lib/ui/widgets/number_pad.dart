import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/game_provider.dart';

class NumberPad extends StatelessWidget {
  const NumberPad({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Erste Reihe: Funktionstasten
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildActionButton(Icons.undo, "Undo", () => provider.undo()),
              _buildActionButton(
                Icons.auto_fix_high,
                "Auto",
                () => provider.fillAllPossibleNotes(),
              ),
              _buildActionButton(
                Icons.delete_outline,
                "Löschen",
                () => provider.setNumber(0),
              ),
              _buildActionButton(
                provider.isNotesMode ? Icons.edit : Icons.edit_outlined,
                "Notiz",
                () => provider.toggleNotesMode(),
                isActive: provider.isNotesMode,
              ),
            ],
          ),
        ),

        // Zweite Reihe: Die Zahlen 1 bis 9
        // Wir nutzen Padding und MainAxisAlignment, um den Platz exakt zu verteilen
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment
                .spaceBetween, // Verteilt die Zahlen gleichmäßig
            children: List.generate(9, (index) {
              int number = index + 1;
              int remaining = provider.getRemainingCount(number);
              bool isCompleted = remaining <= 0;

              return Expanded(
                // Expanded sorgt dafür, dass jeder Button gleich viel Platz bekommt
                child: GestureDetector(
                  onTap: () => provider.setNumber(number),
                  child: Column(
                    children: [
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2.0),
                        height: 45, // Etwas niedriger für kompaktere Displays
                        decoration: BoxDecoration(
                          color: isCompleted
                              ? Colors.grey.shade200
                              : Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Center(
                          child: Text(
                            "$number",
                            style: TextStyle(
                              fontSize: 20, // Schriftgröße leicht reduziert
                              fontWeight: FontWeight.bold,
                              color: isCompleted
                                  ? Colors.grey
                                  : Colors.blue.shade700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isCompleted ? "✔" : "$remaining",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: isCompleted
                              ? Colors.green
                              : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool isActive = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isActive ? Colors.blue.shade700 : Colors.grey.shade100,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 20,
              color: isActive ? Colors.white : Colors.blue.shade700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}
