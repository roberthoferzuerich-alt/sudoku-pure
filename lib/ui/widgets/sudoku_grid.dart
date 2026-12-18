import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/game_provider.dart';
import '../../models/sudoku_cell.dart';

class SudokuGrid extends StatelessWidget {
  const SudokuGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final gameProvider = context.watch<GameProvider>();
    final cells = gameProvider.cells;

    return AspectRatio(
      aspectRatio: 1,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(opacity: animation, child: child);
        },
        child: cells.isEmpty
            ? const Center(
                key: ValueKey('loading'),
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Container(
                key: const ValueKey('grid'),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black, width: 2),
                ),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 9,
                  ),
                  itemCount: 81,
                  itemBuilder: (context, index) {
                    final cell = cells[index];
                    final isSelected = gameProvider.selectedCellIndex == index;
                    final selectedValue = gameProvider.selectedCellValue;

                    // Prüfen, ob diese Zelle gerade Teil einer Animation ist
                    final isCelebrating = gameProvider.celebratingIndices
                        .contains(index);

                    bool isSameNumber = false;
                    if (selectedValue != null &&
                        ((cell.userValue == selectedValue) ||
                            (cell.isLocked &&
                                cell.actualValue == selectedValue))) {
                      isSameNumber = true;
                    }

                    return GestureDetector(
                      onTap: () => gameProvider.selectCell(index),
                      // AnimatedContainer ermöglicht den sanften Farbübergang
                      child: AnimatedContainer(
                        duration: Duration(
                          milliseconds: isCelebrating ? 300 : 600,
                        ),
                        curve: isCelebrating
                            ? Curves.easeOutCubic
                            : Curves.easeIn,
                        decoration: BoxDecoration(
                          // Falls "Celebration", dann Dunkelblau, sonst normales Highlighting
                          color: isCelebrating
                              ? Colors.blue.shade900
                              : _getCellBackgroundColor(
                                  index,
                                  gameProvider,
                                  isSameNumber,
                                ),
                          border: Border(
                            bottom: BorderSide(
                              width: (index ~/ 9 == 2 || index ~/ 9 == 5)
                                  ? 2.5
                                  : 0.5,
                              color: Colors.black,
                            ),
                            right: BorderSide(
                              width: (index % 9 == 2 || index % 9 == 5)
                                  ? 2.5
                                  : 0.5,
                              color: Colors.black,
                            ),
                            top: const BorderSide(width: 0.5),
                            left: const BorderSide(width: 0.5),
                          ),
                        ),
                        child: _buildCellContent(cell, isCelebrating),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }

  Widget _buildCellContent(SudokuCell cell, bool isCelebrating) {
    if (cell.userValue != null || cell.isLocked) {
      final displayValue = cell.isLocked ? cell.actualValue : cell.userValue;
      final isWrong = !cell.isLocked && cell.userValue != cell.actualValue;

      return Center(
        child: Text(
          '$displayValue',
          style: TextStyle(
            fontSize: 22,
            fontWeight: cell.isLocked ? FontWeight.bold : FontWeight.w400,
            // Bei Animation Text weiß färben für besseren Kontrast auf Dunkelblau
            color: isCelebrating
                ? Colors.white
                : (isWrong
                      ? Colors.red
                      : (cell.isLocked ? Colors.black : Colors.blue.shade700)),
          ),
        ),
      );
    }

    // Notizen-Logik (bleibt gleich)
    if (cell.notes.isNotEmpty) {
      return GridView.builder(
        padding: const EdgeInsets.all(2),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
        ),
        itemCount: 9,
        physics: const NeverScrollableScrollPhysics(),
        itemBuilder: (context, i) {
          int noteNum = i + 1;
          return Center(
            child: Text(
              cell.notes.contains(noteNum) ? '$noteNum' : '',
              style: const TextStyle(fontSize: 8, color: Colors.grey),
            ),
          );
        },
      );
    }
    return const SizedBox.shrink();
  }

  Color _getCellBackgroundColor(
    int index,
    GameProvider provider,
    bool isSameNumber,
  ) {
    final selectedIdx = provider.selectedCellIndex;
    if (selectedIdx == null) return Colors.white;
    if (selectedIdx == index) return Colors.blue.withOpacity(0.35);
    if (isSameNumber) return Colors.blue.withOpacity(0.15);

    int row = index ~/ 9;
    int col = index % 9;
    int selRow = selectedIdx ~/ 9;
    int selCol = selectedIdx % 9;

    if (row == selRow || col == selCol) return Colors.grey.withOpacity(0.08);
    return Colors.white;
  }
}
