import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/models/multi_sudoku_models.dart';
import 'package:sudoku/services/multi_sudoku_engine.dart';
import 'package:sudoku/services/qr_codec.dart';

void _assertValidGame(MultiSudokuGame game) {
  for (final sg in game.subgrids) {
    for (int r = 0; r < 9; r++) {
      final rowVals = <int>{};
      final colVals = <int>{};
      for (int c = 0; c < 9; c++) {
        rowVals.add(game.cells['${sg.rowOffset + r},${sg.colOffset + c}']!.actualValue);
        colVals.add(game.cells['${sg.rowOffset + c},${sg.colOffset + r}']!.actualValue);
      }
      expect(rowVals.length, 9);
      expect(colVals.length, 9);
    }
    for (int br = 0; br < 3; br++) {
      for (int bc = 0; bc < 3; bc++) {
        final boxVals = <int>{};
        for (int r = 0; r < 3; r++) {
          for (int c = 0; c < 3; c++) {
            boxVals.add(
              game.cells['${sg.rowOffset + br * 3 + r},${sg.colOffset + bc * 3 + c}']!.actualValue,
            );
          }
        }
        expect(boxVals.length, 9);
      }
    }
  }
}

void main() {
  test('MultiSudokuEngine generates valid overlapping boards for levels 0..9 (incl. 3x6)', () {
    final engine = MultiSudokuEngine();
    for (int ov = 0; ov <= 9; ov++) {
      final game = engine.generateMultiSudoku(overlaps: ov, difficulty: 'Mittel');
      expect(game.subgrids.length, ov == 9 ? 2 : ov + 1);
      if (ov == 9) {
        expect(game.rows, 15);
        expect(game.cols, 12);
        expect(game.cells.length, 144);
      }
      _assertValidGame(game);

      final qr = SudokuQrCodec.encodeGame(game, onlyGivens: true);
      final decoded = SudokuQrCodec.decodePayload(qr);
      expect(decoded, isNotNull);
      expect(decoded!.overlaps, ov);

      final restored = engine.buildGameFromGivens(
        decoded.overlaps,
        decoded.givensMap,
        difficulty: decoded.difficulty,
      );
      expect(restored, isNotNull);
      _assertValidGame(restored!);
    }
  });

  test('SudokuQrCodec builds valid Web App import URI', () {
    final uri = SudokuQrCodec.buildWebAppImportUri(
      'http://127.0.0.1:8765',
      'SP1|4|M|123',
    );
    expect(uri.queryParameters['import'], 'SP1|4|M|123');
  });
}
