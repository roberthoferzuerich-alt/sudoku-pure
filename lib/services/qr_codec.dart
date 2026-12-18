import '../models/multi_sudoku_models.dart';
import 'multi_sudoku_engine.dart';

class DecodedQrPuzzle {
  final int overlaps;
  final String difficulty;
  final Map<String, int> givensMap;

  const DecodedQrPuzzle({
    required this.overlaps,
    required this.difficulty,
    required this.givensMap,
  });
}

/// 100 % kompatibel mit `web_app/js/qr-codec.js` (Format: `SP1|<overlaps>|<diffCode>|<RLE>`)
class SudokuQrCodec {
  static const Map<String, String> _diffToCode = {
    'Einfach': 'E',
    'Mittel': 'M',
    'Schwer': 'S',
    'Experte': 'X',
    'Gescannt': 'G',
  };

  static const Map<String, String> _codeToDiff = {
    'E': 'Einfach',
    'M': 'Mittel',
    'S': 'Schwer',
    'X': 'Experte',
    'G': 'Gescannt',
  };

  static List<String> getOrderedKeys(int overlaps) {
    final config = MultiSudokuEngine.getLayoutConfig(overlaps);
    final keys = config.cellSubgrids.keys.toList();
    keys.sort((a, b) {
      final pa = a.split(',');
      final pb = b.split(',');
      final ar = int.parse(pa[0]);
      final ac = int.parse(pa[1]);
      final br = int.parse(pb[0]);
      final bc = int.parse(pb[1]);
      return ar != br ? ar.compareTo(br) : ac.compareTo(bc);
    });
    return keys;
  }

  static String encodeGame(MultiSudokuGame game, {bool onlyGivens = true}) {
    final overlaps = game.mode == 'multi' ? game.overlaps : 0;
    final diffCode = _diffToCode[game.difficulty] ?? 'M';
    final keys = getOrderedKeys(overlaps);

    final buffer = StringBuffer();
    int zeroRun = 0;

    void flushZeros() {
      while (zeroRun > 0) {
        final chunk = zeroRun > 26 ? 26 : zeroRun;
        buffer.writeCharCode(96 + chunk);
        zeroRun -= chunk;
      }
    }

    for (final key in keys) {
      final cell = game.cells[key];
      int val = 0;
      if (cell != null) {
        if (onlyGivens) {
          val = cell.isLocked ? cell.actualValue : 0;
        } else {
          val = cell.isLocked ? cell.actualValue : (cell.userValue ?? 0);
        }
      }
      if (val >= 1 && val <= 9) {
        flushZeros();
        buffer.write(val);
      } else {
        zeroRun++;
      }
    }
    flushZeros();

    return 'SP1|$overlaps|$diffCode|${buffer.toString()}';
  }

  static String encodeGivens(
    int overlaps,
    Map<String, int> givensMap, {
    String difficulty = 'Gescannt',
  }) {
    final diffCode = _diffToCode[difficulty] ?? 'G';
    final keys = getOrderedKeys(overlaps);
    final buffer = StringBuffer();
    int zeroRun = 0;

    void flushZeros() {
      while (zeroRun > 0) {
        final chunk = zeroRun > 26 ? 26 : zeroRun;
        buffer.writeCharCode(96 + chunk);
        zeroRun -= chunk;
      }
    }

    for (final key in keys) {
      final val = givensMap[key] ?? 0;
      if (val >= 1 && val <= 9) {
        flushZeros();
        buffer.write(val);
      } else {
        zeroRun++;
      }
    }
    flushZeros();
    return 'SP1|$overlaps|$diffCode|${buffer.toString()}';
  }

  static DecodedQrPuzzle? decodePayload(String payload) {
    final trimmed = payload.trim();
    final parts = trimmed.split('|');
    if (parts.length != 4 || parts[0] != 'SP1') return null;

    final overlaps = int.tryParse(parts[1]);
    if (overlaps == null || overlaps < 0 || overlaps > 13) return null;

    final difficulty = _codeToDiff[parts[2]] ?? 'Mittel';
    final rle = parts[3];
    final keys = getOrderedKeys(overlaps);
    final digits = <int>[];

    for (int i = 0; i < rle.length; i++) {
      final code = rle.codeUnitAt(i);
      if (code >= 49 && code <= 57) {
        digits.add(code - 48);
      } else if (code >= 97 && code <= 122) {
        final count = code - 96;
        for (int z = 0; z < count; z++) {
          digits.add(0);
        }
      } else {
        return null;
      }
    }

    if (digits.length != keys.length) return null;

    final givensMap = <String, int>{};
    for (int i = 0; i < keys.length; i++) {
      if (digits[i] != 0) givensMap[keys[i]] = digits[i];
    }

    return DecodedQrPuzzle(
      overlaps: overlaps,
      difficulty: difficulty,
      givensMap: givensMap,
    );
  }

  /// Erzeugt den direkten Import-Link für Sudoku Pure Web
  static Uri buildWebAppImportUri(String webAppBaseUrl, String payload) {
    final cleaned = webAppBaseUrl.trim().isEmpty
        ? 'http://127.0.0.1:8765'
        : webAppBaseUrl.trim();
    final base = Uri.parse(cleaned);
    return base.replace(
      queryParameters: {...base.queryParameters, 'import': payload},
    );
  }
}
