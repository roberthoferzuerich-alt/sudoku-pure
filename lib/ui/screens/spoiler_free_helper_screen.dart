import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/multi_sudoku_models.dart';
import '../../providers/multi_game_provider.dart';
import 'multi_game_screen.dart';

class SpoilerFreeHelperScreen extends StatefulWidget {
  final String title;
  final String printNo;
  final List<MultiSudokuGame> puzzles;

  const SpoilerFreeHelperScreen({
    super.key,
    required this.title,
    required this.printNo,
    required this.puzzles,
  });

  @override
  State<SpoilerFreeHelperScreen> createState() =>
      _SpoilerFreeHelperScreenState();
}

class _SpoilerFreeHelperScreenState extends State<SpoilerFreeHelperScreen> {
  int _activeIndex = 0;
  final Map<int, Set<String>> _revealed = {};

  Set<String> get _currentRevealed =>
      _revealed.putIfAbsent(_activeIndex, () => <String>{});

  @override
  Widget build(BuildContext context) {
    final game = widget.puzzles[_activeIndex];
    final screenW = MediaQuery.of(context).size.width - 28;
    final cellSize = (screenW / game.cols).clamp(15.0, 34.0);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Helfer ${widget.printNo.isNotEmpty ? widget.printNo : ''} · ${widget.title}',
          style: const TextStyle(fontSize: 15),
        ),
        actions: [
          IconButton(
            tooltip: 'Alle aufgedeckten Felder verstecken',
            icon: const Icon(Icons.visibility_off_outlined),
            onPressed: () {
              setState(() => _revealed[_activeIndex] = <String>{});
            },
          ),
          IconButton(
            tooltip: 'Komplett digital weiterspielen',
            icon: const Icon(Icons.play_arrow_rounded),
            onPressed: () {
              context.read<MultiGameProvider>().loadGame(game);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MultiGameScreen()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (widget.puzzles.length > 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: List.generate(widget.puzzles.length, (i) {
                  final sel = i == _activeIndex;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('Rätsel #${i + 1}'),
                      selected: sel,
                      onSelected: (_) => setState(() => _activeIndex = i),
                    ),
                  );
                }),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Text(
              'Tippe auf ein leeres Feld, um nur diese eine Ziffer aufzudecken (erneut tippen zum Verstecken).',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: InteractiveViewer(
              minScale: 0.6,
              maxScale: 3.0,
              boundaryMargin: const EdgeInsets.all(36),
              child: Center(
                child: Column(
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

                        final isRev = _currentRevealed.contains(key);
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

                        Color bg = cell.isOverlap
                            ? Colors.blue.shade50
                            : Colors.white;
                        if (isRev) bg = Colors.green.shade100;

                        return GestureDetector(
                          onTap: cell.isLocked
                              ? null
                              : () {
                                  setState(() {
                                    if (isRev) {
                                      _currentRevealed.remove(key);
                                    } else {
                                      _currentRevealed.add(key);
                                    }
                                  });
                                },
                          child: Container(
                            width: cellSize,
                            height: cellSize,
                            decoration: BoxDecoration(
                              color: bg,
                              border: Border(
                                top: BorderSide(
                                  width: bTop ? 1.8 : 0.4,
                                  color: bTop
                                      ? Colors.black
                                      : Colors.grey.shade500,
                                ),
                                bottom: BorderSide(
                                  width: bBottom ? 1.8 : 0.4,
                                  color: bBottom
                                      ? Colors.black
                                      : Colors.grey.shade500,
                                ),
                                left: BorderSide(
                                  width: bLeft ? 1.8 : 0.4,
                                  color: bLeft
                                      ? Colors.black
                                      : Colors.grey.shade500,
                                ),
                                right: BorderSide(
                                  width: bRight ? 1.8 : 0.4,
                                  color: bRight
                                      ? Colors.black
                                      : Colors.grey.shade500,
                                ),
                              ),
                            ),
                            child: Center(
                              child: cell.isLocked
                                  ? Text(
                                      '${cell.actualValue}',
                                      style: TextStyle(
                                        fontSize: cellSize * 0.54,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    )
                                  : isRev
                                      ? Text(
                                          '${cell.actualValue}',
                                          style: TextStyle(
                                            fontSize: cellSize * 0.54,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.green.shade800,
                                          ),
                                        )
                                      : const SizedBox.shrink(),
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
        ],
      ),
    );
  }
}
