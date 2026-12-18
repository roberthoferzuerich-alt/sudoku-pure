import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku/models/multi_sudoku_models.dart';
import 'package:sudoku/providers/multi_game_provider.dart';
import 'package:sudoku/services/multi_sudoku_engine.dart';
import 'package:sudoku/ui/screens/multi_game_screen.dart';

MultiSudokuGame _buildDummyGame(int overlaps) {
  final cfg = MultiSudokuEngine.getLayoutConfig(overlaps);
  final cells = <String, MultiSudokuCell>{};
  cfg.cellSubgrids.forEach((key, subgrids) {
    final parts = key.split(',');
    final r = int.parse(parts[0]);
    final c = int.parse(parts[1]);
    cells[key] = MultiSudokuCell(
      row: r,
      col: c,
      actualValue: ((r + c) % 9) + 1,
      isLocked: (r + c).isEven,
      subgrids: subgrids,
    );
  });
  return MultiSudokuGame(
    mode: 'multi',
    overlaps: cfg.overlaps,
    title: cfg.title,
    difficulty: 'Mittel',
    rows: cfg.rows,
    cols: cfg.cols,
    subgrids: cfg.subgrids,
    cells: cells,
  );
}

void main() {
  testWidgets(
    'Samurai-Stern (8er) renders on narrow phone without layout overflow',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final provider = MultiGameProvider();
      provider.loadGame(_buildDummyGame(7));
      addTearDown(() {
        provider.pauseTimer();
        provider.dispose();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<MultiGameProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: MultiGameScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Samurai-Stern (8er)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Mega-Samurai (9er-Kreuz) renders in landscape without layout overflow',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final provider = MultiGameProvider();
      provider.loadGame(_buildDummyGame(8));
      addTearDown(() {
        provider.pauseTimer();
        provider.dispose();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<MultiGameProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: MultiGameScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Mega-Samurai (9er-Kreuz)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
