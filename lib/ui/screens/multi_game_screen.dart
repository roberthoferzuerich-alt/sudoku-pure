import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/multi_sudoku_models.dart';
import '../../providers/multi_game_provider.dart';
import '../../services/print_service.dart';
import '../../services/qr_codec.dart';

class MultiGameScreen extends StatefulWidget {
  const MultiGameScreen({super.key});

  @override
  State<MultiGameScreen> createState() => _MultiGameScreenState();
}

class _MultiGameScreenState extends State<MultiGameScreen> {
  late ConfettiController _confettiController;
  bool _dialogShown = false;

  @override
  void initState() {
    super.initState();
    _confettiController =
        ConfettiController(duration: const Duration(seconds: 3));
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  void _checkEnd(MultiGameProvider provider) {
    if (provider.isGameOver && !_dialogShown) {
      _dialogShown = true;
      if (provider.isWon) _confettiController.play();
      Future.delayed(const Duration(milliseconds: 600), () {
        if (!mounted) return;
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: Text(
              provider.isWon ? '🎉 Gewonnen!' : '💀 Game Over',
              textAlign: TextAlign.center,
            ),
            content: Text(
              provider.isWon
                  ? 'Stark! Gelöst in ${provider.formattedTime} mit ${provider.score} Punkten.'
                  : 'Leider ${provider.maxErrors} Fehler erreicht.',
              textAlign: TextAlign.center,
            ),
            actions: [
              TextButton(
                onPressed: () {
                  _dialogShown = false;
                  Navigator.pop(ctx);
                  Navigator.pop(context);
                },
                child: const Text('Zurück'),
              ),
              ElevatedButton(
                onPressed: () {
                  _dialogShown = false;
                  Navigator.pop(ctx);
                  final g = provider.game;
                  if (g != null) {
                    provider.startNewMultiGame(
                      overlaps: g.overlaps,
                      difficulty: g.difficulty,
                    );
                  }
                },
                child: const Text('Neues Multi-Sudoku'),
              ),
            ],
          ),
        );
      });
    }
  }

  void _showWebExportDialog(MultiGameProvider provider) {
    final g = provider.game;
    if (g == null) return;
    final payload = SudokuQrCodec.encodeGame(g, onlyGivens: true);
    final urlCtrl = TextEditingController(text: provider.webAppUrl);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('In Web-App exportieren'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Scanne den QR-Code in der Web-App oder öffne den Direktlink:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(8),
                color: Colors.white,
                child: QrImageView(data: payload, size: 180),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Web-App URL',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: payload));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Rätsel-Code kopiert!')),
              );
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Code kopieren'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              await provider.setWebAppUrl(urlCtrl.text);
              final uri = SudokuQrCodec.buildWebAppImportUri(
                urlCtrl.text,
                payload,
              );
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            },
            icon: const Icon(Icons.open_in_browser, size: 18),
            label: const Text('Web-App öffnen'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MultiGameProvider>();
    final game = provider.game;

    if (provider.isGameOver && !_dialogShown) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkEnd(provider));
    }

    if (game == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Multi-Sudoku')),
        body: const Center(child: Text('Kein aktives Multi-Sudoku geladen.')),
      );
    }

    return PopScope(
      onPopInvokedWithResult: (_, _) => provider.pauseTimer(),
      child: Stack(
        children: [
          Scaffold(
            appBar: AppBar(
              title: Text(
                game.title,
                style: const TextStyle(fontSize: 16),
              ),
              actions: [
                IconButton(
                  tooltip: 'In Web-App exportieren',
                  icon: const Icon(Icons.share),
                  onPressed: () => _showWebExportDialog(provider),
                ),
                IconButton(
                  tooltip: 'Drucken',
                  icon: const Icon(Icons.print),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      builder: (ctx) => SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              leading: const Icon(Icons.print),
                              title: const Text('Ohne Lösungsseite drucken'),
                              onTap: () {
                                Navigator.pop(ctx);
                                PrintService.printBooklet(
                                  puzzles: [game],
                                  paper: PrintPaperOption.a4Portrait,
                                  perPage: 1,
                                  title: 'Sudoku Pure – ${game.title}',
                                  includeQr: true,
                                  includeCover: false,
                                  includeSolutions: false,
                                  onlyGivens: false,
                                );
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.key),
                              title: const Text('Mit Lösungsseite drucken'),
                              onTap: () {
                                Navigator.pop(ctx);
                                PrintService.printBooklet(
                                  puzzles: [game],
                                  paper: PrintPaperOption.a4Portrait,
                                  perPage: 1,
                                  title: 'Sudoku Pure – ${game.title}',
                                  includeQr: true,
                                  includeCover: false,
                                  includeSolutions: true,
                                  onlyGivens: false,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Fehler: ${provider.errors}/${provider.maxErrors}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: provider.errors > 0 ? Colors.red : null,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Punkte: ${provider.score}'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              provider.formattedTime,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: InteractiveViewer(
                      minScale: 0.6,
                      maxScale: 5.0,
                      boundaryMargin: const EdgeInsets.all(40),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _buildMultiGrid(game, provider),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (provider.activeHint != null)
                    Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        border: Border.all(color: Colors.amber.shade700),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  provider.activeHint!.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: Colors.amber.shade900,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  provider.activeHint!.reason,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: provider.applyActiveHint,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade600,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                            ),
                            child: const Text(
                              'Einsetzen',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: provider.clearHint,
                          ),
                        ],
                      ),
                    ),
                  _buildControls(provider),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMultiGrid(MultiSudokuGame game, MultiGameProvider provider) {
    final screenW = MediaQuery.of(context).size.width - 24;
    final cellSize = (screenW / game.cols).clamp(14.0, 34.0);
    final selectedKey = provider.selectedKey;
    final selectedCell = selectedKey != null ? game.cells[selectedKey] : null;
    final selectedVal = selectedCell == null
        ? null
        : (selectedCell.isLocked
            ? selectedCell.actualValue
            : selectedCell.userValue);
    final Set<String> peerSet = selectedKey != null
        ? provider.getPeerKeys(selectedKey).toSet()
        : <String>{};

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(game.rows, (r) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(game.cols, (c) {
            final key = '$r,$c';
            final cell = game.cells[key];
            if (cell == null) {
              return SizedBox(width: cellSize, height: cellSize);
            }

            final displayVal = cell.isLocked ? cell.actualValue : cell.userValue;
            final isWrong = !cell.isLocked &&
                cell.userValue != null &&
                cell.userValue != cell.actualValue;
            final isSelected = selectedKey == key;
            final isSame = selectedVal != null && displayVal == selectedVal;
            final isPeer = peerSet.contains(key);
            final isCelebrating = provider.celebratingKeys.contains(key);

            Color bg = cell.isOverlap ? Colors.blue.shade50 : Colors.white;
            if (isPeer) bg = Colors.grey.shade200;
            if (isSame) bg = Colors.blue.shade100;
            if (isSelected) bg = Colors.blue.shade300;
            if (provider.activeHint != null) {
              if (provider.activeHint!.key == key) {
                bg = Colors.amber.shade300;
              } else if (provider.activeHint!.regionKeys.contains(key)) {
                bg = Colors.amber.shade100;
              }
            }
            if (isCelebrating) bg = Colors.blue.shade900;

            bool bTop = false;
            bool bBottom = false;
            bool bLeft = false;
            bool bRight = false;
            for (final sgId in cell.subgrids) {
              final sg = game.subgrids[sgId];
              final lr = r - sg.rowOffset;
              final lc = c - sg.colOffset;
              if (lr == 0 || lr % 3 == 0) bTop = true;
              if (lr == 8 || lr % 3 == 2) bBottom = true;
              if (lc == 0 || lc % 3 == 0) bLeft = true;
              if (lc == 8 || lc % 3 == 2) bRight = true;
            }

            return GestureDetector(
              onTap: () => provider.selectCell(key),
              child: Container(
                width: cellSize,
                height: cellSize,
                decoration: BoxDecoration(
                  color: bg,
                  border: Border(
                    top: BorderSide(
                      width: bTop ? 1.8 : 0.4,
                      color: bTop ? Colors.black : Colors.grey.shade500,
                    ),
                    bottom: BorderSide(
                      width: bBottom ? 1.8 : 0.4,
                      color: bBottom ? Colors.black : Colors.grey.shade500,
                    ),
                    left: BorderSide(
                      width: bLeft ? 1.8 : 0.4,
                      color: bLeft ? Colors.black : Colors.grey.shade500,
                    ),
                    right: BorderSide(
                      width: bRight ? 1.8 : 0.4,
                      color: bRight ? Colors.black : Colors.grey.shade500,
                    ),
                  ),
                ),
                child: Center(
                  child: displayVal != null
                      ? Text(
                          '$displayVal',
                          style: TextStyle(
                            fontSize: cellSize * 0.54,
                            fontWeight: cell.isLocked
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: isCelebrating
                                ? Colors.white
                                : (isWrong
                                    ? Colors.red
                                    : (cell.isLocked
                                        ? Colors.black
                                        : Colors.blue.shade800)),
                          ),
                        )
                      : cell.notes.isNotEmpty
                          ? Text(
                              cell.notes.join(''),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: (cellSize * 0.26).clamp(6.0, 9.0),
                                color: Colors.grey.shade700,
                                height: 1.0,
                              ),
                            )
                          : const SizedBox.shrink(),
                ),
              ),
            );
          }),
        );
      }),
    );
  }

  Widget _buildControls(MultiGameProvider provider) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _toolBtn(Icons.undo, 'Undo', provider.undo),
              _toolBtn(Icons.auto_fix_high, 'Auto', provider.fillAllPossibleNotes),
              _toolBtn(Icons.delete_outline, 'Löschen', () => provider.setNumber(0)),
              _toolBtn(
                provider.isNotesMode ? Icons.edit : Icons.edit_outlined,
                'Notiz',
                provider.toggleNotesMode,
                active: provider.isNotesMode,
              ),
              _toolBtn(Icons.lightbulb_outline, 'Tipp', provider.giveHint),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(9, (i) {
              final n = i + 1;
              final rem = provider.getRemainingCount(n);
              final done = rem <= 0;
              return Expanded(
                child: GestureDetector(
                  onTap: () => provider.setNumber(n),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: done ? Colors.grey.shade200 : Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '$n',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: done ? Colors.grey : Colors.blue.shade800,
                          ),
                        ),
                        Text(
                          done ? '✔' : '$rem',
                          style: TextStyle(
                            fontSize: 10,
                            color: done ? Colors.green : Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _toolBtn(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool active = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor:
                  active ? Colors.blue.shade700 : Colors.grey.shade200,
              child: Icon(
                icon,
                size: 18,
                color: active ? Colors.white : Colors.blue.shade800,
              ),
            ),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 10)),
          ],
        ),
      ),
    );
  }
}
