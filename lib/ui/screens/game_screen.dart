import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sudoku/ui/screens/about_screen.dart';
import 'package:sudoku/ui/screens/help_screen.dart';
import '../../providers/game_provider.dart';
import '../widgets/sudoku_grid.dart';
import '../widgets/number_pad.dart';
import 'package:confetti/confetti.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late ConfettiController _confettiController;
  bool _dialogShown = false; // Verhindert mehrfaches Öffnen des Dialogs

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 3),
    );
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  void _handleGameEnd(GameProvider provider) {
    // Nur ausführen, wenn Spiel vorbei ist und Dialog noch nicht angezeigt wurde
    if (provider.isGameOver && !_dialogShown) {
      _dialogShown = true; // Sperre setzen

      if (provider.isWon) {
        _confettiController.play();
      }

      // Kurze Verzögerung für die Animationen (Wellen/Konfetti)
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) {
          _showGameOverDialog(context, provider);
        }
      });
    }
  }

  void _showGameOverDialog(BuildContext context, GameProvider provider) {
    final bool won = provider.isWon;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          won ? "🎉 Gewonnen!" : "💀 Game Over",
          textAlign: TextAlign.center,
        ),
        content: Text(
          won
              ? "Super! Du hast das Rätsel in ${provider.formattedTime} gelöst."
              : "Leider hast du zu viele Fehler gemacht.",
          textAlign: TextAlign.center,
        ),
        actions: [
          Center(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade700,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                _dialogShown = false; // Reset für das nächste Spiel
                Navigator.of(context).pop(); // Dialog zu
                Navigator.of(context).pop(); // Zurück zum Home
              },
              child: const Text(
                "Zurück zum Hauptmenü",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _printGame(GameProvider provider) async {
    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Center(
            child: pw.Column(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text(
                  'Sudoku Pure',
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Text('Schwierigkeit: ${provider.currentDifficulty}'),
                pw.SizedBox(height: 30),
                _buildSudokuGridPdf(provider),
                pw.SizedBox(height: 20),
                pw.Text(
                  'Viel Spaß beim Lösen!',
                  style: const pw.TextStyle(
                    fontSize: 12,
                    color: PdfColors.grey,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
    );
  }

  pw.Widget _buildSudokuGridPdf(GameProvider provider) {
    // Wir bauen das Grid aus verschachtelten Containern, um die dicken Linien
    // zwischen den 3x3 Blöcken sauber darzustellen.
    return pw.Container(
      width: 400,
      height: 400,
      decoration: pw.BoxDecoration(border: pw.Border.all(width: 2)),
      child: pw.Column(
        children: List.generate(3, (blockRow) {
          return pw.Expanded(
            child: pw.Row(
              children: List.generate(3, (blockCol) {
                return pw.Expanded(
                  child: pw.Container(
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(width: 1),
                    ),
                    child: pw.Column(
                      children: List.generate(3, (cellRow) {
                        return pw.Expanded(
                          child: pw.Row(
                            children: List.generate(3, (cellCol) {
                              int row = blockRow * 3 + cellRow;
                              int col = blockCol * 3 + cellCol;
                              int index = row * 9 + col;
                              final cell = provider.cells[index];

                              // Wert anzeigen: Entweder Benutzereingabe oder Vorgabe
                              String? text;
                              if (cell.userValue != null) {
                                text = cell.userValue.toString();
                              } else if (cell.isLocked) {
                                text = cell.actualValue.toString();
                              }

                              return pw.Expanded(
                                child: pw.Container(
                                  decoration: pw.BoxDecoration(
                                    border: pw.Border.all(
                                      width: 0.2,
                                      color: PdfColors.grey,
                                    ),
                                  ),
                                  child: pw.Center(
                                    child: text != null
                                        ? pw.Text(
                                            text,
                                            style: pw.TextStyle(
                                              fontSize: 18,
                                              fontWeight: cell.isLocked
                                                  ? pw.FontWeight.bold
                                                  : pw.FontWeight.normal,
                                            ),
                                          )
                                        : pw.Container(),
                                  ),
                                ),
                              );
                            }),
                          ),
                        );
                      }),
                    ),
                  ),
                );
              }),
            ),
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gameProvider = context.watch<GameProvider>();

    // Prüfen, ob Spiel zu Ende ist (nach dem Build)
    if (gameProvider.isGameOver && !_dialogShown) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _handleGameEnd(gameProvider),
      );
    }

    return Stack(
      children: [
        Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.black54),
              onPressed: () => Navigator.of(context).pop(),
            ),
            backgroundColor: Colors.white,
            elevation: 0,
            actions: [
              IconButton(
                icon: const Icon(Icons.print, color: Colors.black54),
                onPressed: () => _printGame(gameProvider),
              ),
              IconButton(
                icon: const Icon(Icons.help_outline, color: Colors.black54),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const HelpScreen()),
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.settings_outlined,
                  color: Colors.black54,
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const AboutScreen()),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              // Statusleiste
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Column(
                  children: [
                    Text(
                      "Sudoku Pure",
                      style: TextStyle(
                        color: Colors.blue.shade800,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Fehler: ${gameProvider.errors}/3",
                            style: TextStyle(
                              color: gameProvider.errors > 0
                                  ? Colors.red
                                  : Colors.grey.shade600,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            gameProvider
                                .currentDifficulty, // Nutzt den echten Wert (Einfach, Mittel, Schwer)
                            style: const TextStyle(
                              color: Colors.grey,
                              fontWeight: FontWeight.w500,
                            ),
                          ), // Später durch Variable ersetzen
                          Text(
                            gameProvider.formattedTime,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Gitter
              const Expanded(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(12.0),
                    child: SudokuGrid(),
                  ),
                ),
              ),

              // Eingabe
              const NumberPad(),
              const SizedBox(height: 40),
            ],
          ),
        ),

        // Konfetti Overlay
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _confettiController,
            blastDirectionality: BlastDirectionality.explosive,
            shouldLoop: false,
            colors: const [
              Colors.blue,
              Colors.green,
              Colors.orange,
              Colors.pink,
              Colors.purple,
            ],
            gravity: 0.3,
          ),
        ),
      ],
    );
  }
}
