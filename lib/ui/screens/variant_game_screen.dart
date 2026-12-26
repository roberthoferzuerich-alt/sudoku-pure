import 'dart:async';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import '../../services/variant_sudoku_engine.dart';

class VariantGameScreen extends StatefulWidget {
  final int gridSize;
  final String variant;
  final String difficulty;
  final int maxErrors;
  final bool highlightErrors;
  final bool showTimer;

  const VariantGameScreen({
    super.key,
    required this.gridSize,
    required this.variant,
    required this.difficulty,
    this.maxErrors = 3,
    this.highlightErrors = true,
    this.showTimer = true,
  });

  @override
  State<VariantGameScreen> createState() => _VariantGameScreenState();
}

class _VariantGameScreenState extends State<VariantGameScreen> {
  final VariantSudokuEngine _engine = VariantSudokuEngine();
  late ConfettiController _confetti;
  late VariantSudokuGame _game;
  int? _selectedIdx;
  int _errors = 0;
  int _seconds = 0;
  bool _isOver = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 3));
    _startNew();
  }

  void _startNew() {
    _timer?.cancel();
    _game = _engine.generate(
      size: widget.gridSize,
      variant: widget.variant,
      difficulty: widget.difficulty,
    );
    _selectedIdx = null;
    _errors = 0;
    _seconds = 0;
    _isOver = false;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isOver && mounted) setState(() => _seconds++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _confetti.dispose();
    super.dispose();
  }

  String get _formattedTime {
    final m = (_seconds ~/ 60).toString().padLeft(2, '0');
    final s = (_seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _setNumber(int val) {
    if (_selectedIdx == null || _isOver) return;
    final cell = _game.cells[_selectedIdx!];
    if (cell.isLocked) return;

    setState(() {
      if (val != 0 && val != cell.actualValue) {
        _errors++;
        if (widget.maxErrors > 0 && _errors >= widget.maxErrors) {
          _isOver = true;
          _timer?.cancel();
          _showEndDialog(won: false);
        }
      }
      cell.userValue = val == 0 ? null : val;

      if (_game.cells.every((c) => c.isSolved)) {
        _isOver = true;
        _timer?.cancel();
        _confetti.play();
        _showEndDialog(won: true);
      }
    });
  }

  void _showEndDialog({required bool won}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(won ? '🎉 Gewonnen!' : '💀 Game Over'),
        content: Text(
          won
              ? 'Super! ${_game.title} gelöst in $_formattedTime.'
              : 'Leider zu viele Fehler ($_errors/${widget.maxErrors}).',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('Zurück'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(_startNew);
            },
            child: const Text('Neues Spiel'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = _game.size;
    final screenW = MediaQuery.of(context).size.width - 24;
    final cellSize = (screenW / size).clamp(18.0, size <= 6 ? 56.0 : 38.0);
    final selectedVal = _selectedIdx == null
        ? null
        : (_game.cells[_selectedIdx!].isLocked
            ? _game.cells[_selectedIdx!].actualValue
            : _game.cells[_selectedIdx!].userValue);

    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            title: Text(
              '${_game.title} · ${_game.difficulty}',
              style: const TextStyle(fontSize: 16),
            ),
            actions: [
              IconButton(
                tooltip: 'Neues Spiel',
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(_startNew),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      widget.maxErrors > 0
                          ? 'Fehler: $_errors/${widget.maxErrors}'
                          : 'Fehler: $_errors (∞)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _errors > 0 ? Colors.red : null,
                      ),
                    ),
                    if (widget.showTimer)
                      Text(
                        '⏱ $_formattedTime',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.6,
                  maxScale: 3.0,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(size, (r) {
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(size, (c) {
                            final idx = r * size + c;
                            final cell = _game.cells[idx];
                            final val = cell.isLocked
                                ? cell.actualValue
                                : cell.userValue;
                            final isWrong = widget.highlightErrors &&
                                !cell.isLocked &&
                                cell.userValue != null &&
                                cell.userValue != cell.actualValue;
                            final isSel = _selectedIdx == idx;
                            final isSame =
                                selectedVal != null && val == selectedVal;

                            Color bg = Colors.white;
                            if (_game.variant == 'diagonal' &&
                                (r == c || r + c == size - 1)) {
                              bg = Colors.purple.shade50;
                            }
                            if (_game.variant == 'hyper' &&
                                VariantSudokuEngine.getHyperWindowIndex(r, c) !=
                                    -1) {
                              bg = Colors.green.shade50;
                            }
                            if (isSame) bg = Colors.blue.shade100;
                            if (isSel) bg = Colors.blue.shade300;
                            if (isWrong) bg = Colors.red.shade100;

                            return GestureDetector(
                              onTap: () => setState(() => _selectedIdx = idx),
                              child: Container(
                                width: cellSize,
                                height: cellSize,
                                decoration: BoxDecoration(
                                  color: bg,
                                  border: Border(
                                    top: BorderSide(
                                      width:
                                          (r == 0 || r % _game.boxR == 0)
                                              ? 2.0
                                              : 0.5,
                                      color: Colors.black,
                                    ),
                                    bottom: BorderSide(
                                      width: (r == size - 1 ||
                                              r % _game.boxR == _game.boxR - 1)
                                          ? 2.0
                                          : 0.5,
                                      color: Colors.black,
                                    ),
                                    left: BorderSide(
                                      width:
                                          (c == 0 || c % _game.boxC == 0)
                                              ? 2.0
                                              : 0.5,
                                      color: Colors.black,
                                    ),
                                    right: BorderSide(
                                      width: (c == size - 1 ||
                                              c % _game.boxC == _game.boxC - 1)
                                          ? 2.0
                                          : 0.5,
                                      color: Colors.black,
                                    ),
                                  ),
                                ),
                                child: Center(
                                  child: val != null
                                      ? Text(
                                          VariantSudokuEngine.valueToSymbol(
                                            val,
                                            size,
                                          ),
                                          style: TextStyle(
                                            fontSize: cellSize * 0.52,
                                            fontWeight: cell.isLocked
                                                ? FontWeight.bold
                                                : FontWeight.w500,
                                            color: isWrong
                                                ? Colors.red
                                                : (cell.isLocked
                                                    ? Colors.black
                                                    : Colors.blue.shade800),
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                            );
                          }),
                        );
                      }),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 14),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    ...List.generate(size, (i) {
                      final n = i + 1;
                      return SizedBox(
                        width: size <= 9 ? 36 : 38,
                        height: 40,
                        child: ElevatedButton(
                          onPressed: () => _setNumber(n),
                          style: ElevatedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            backgroundColor: Colors.blue.shade50,
                            foregroundColor: Colors.blue.shade800,
                          ),
                          child: Text(
                            VariantSudokuEngine.valueToSymbol(n, size),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      );
                    }),
                    SizedBox(
                      width: 44,
                      height: 40,
                      child: OutlinedButton(
                        onPressed: () => _setNumber(0),
                        style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                        child: const Icon(Icons.backspace_outlined, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            shouldLoop: false,
          ),
        ),
      ],
    );
  }
}
