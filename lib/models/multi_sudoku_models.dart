class SubgridOffset {
  final int id;
  final int rowOffset;
  final int colOffset;
  final String name;

  const SubgridOffset({
    required this.id,
    required this.rowOffset,
    required this.colOffset,
    required this.name,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'rowOffset': rowOffset,
        'colOffset': colOffset,
        'name': name,
      };

  factory SubgridOffset.fromJson(Map<String, dynamic> json) => SubgridOffset(
        id: json['id'] as int,
        rowOffset: json['rowOffset'] as int,
        colOffset: json['colOffset'] as int,
        name: (json['name'] as String?) ?? '',
      );
}

class MultiSudokuCell {
  final int row;
  final int col;
  final int actualValue;
  int? userValue;
  final bool isLocked;
  List<int> notes;
  final List<int> subgrids;

  MultiSudokuCell({
    required this.row,
    required this.col,
    required this.actualValue,
    this.userValue,
    required this.isLocked,
    List<int>? notes,
    required this.subgrids,
  }) : notes = notes != null ? List<int>.from(notes) : <int>[];

  String get key => '$row,$col';
  bool get isOverlap => subgrids.length > 1;
  bool get isSolved =>
      isLocked || (userValue != null && userValue == actualValue);

  MultiSudokuCell copy() => MultiSudokuCell(
        row: row,
        col: col,
        actualValue: actualValue,
        userValue: userValue,
        isLocked: isLocked,
        notes: List<int>.from(notes),
        subgrids: List<int>.from(subgrids),
      );

  Map<String, dynamic> toJson() => {
        'row': row,
        'col': col,
        'actualValue': actualValue,
        'userValue': userValue,
        'isLocked': isLocked,
        'notes': notes,
        'subgrids': subgrids,
      };

  factory MultiSudokuCell.fromJson(Map<String, dynamic> json) =>
      MultiSudokuCell(
        row: json['row'] as int,
        col: json['col'] as int,
        actualValue: json['actualValue'] as int,
        userValue: json['userValue'] as int?,
        isLocked: json['isLocked'] as bool,
        notes: (json['notes'] as List<dynamic>? ?? [])
            .map((e) => e as int)
            .toList(),
        subgrids: (json['subgrids'] as List<dynamic>? ?? [])
            .map((e) => e as int)
            .toList(),
      );
}

class MultiSudokuLayoutConfig {
  final int overlaps;
  final int sudokuCount;
  final String title;
  final int rows;
  final int cols;
  final List<SubgridOffset> subgrids;
  final Map<String, List<int>> cellSubgrids;
  final int totalCells;
  final int overlapCells;

  const MultiSudokuLayoutConfig({
    required this.overlaps,
    required this.sudokuCount,
    required this.title,
    required this.rows,
    required this.cols,
    required this.subgrids,
    required this.cellSubgrids,
    required this.totalCells,
    required this.overlapCells,
  });
}

class MultiSudokuGame {
  final String mode; // 'classic' oder 'multi'
  final int overlaps;
  final String title;
  final String difficulty;
  final int rows;
  final int cols;
  final List<SubgridOffset> subgrids;
  final Map<String, MultiSudokuCell> cells;

  MultiSudokuGame({
    required this.mode,
    required this.overlaps,
    required this.title,
    required this.difficulty,
    required this.rows,
    required this.cols,
    required this.subgrids,
    required this.cells,
  });

  Map<String, dynamic> toJson() => {
        'mode': mode,
        'overlaps': overlaps,
        'title': title,
        'difficulty': difficulty,
        'rows': rows,
        'cols': cols,
        'subgrids': subgrids.map((s) => s.toJson()).toList(),
        'cells': cells.map((k, v) => MapEntry(k, v.toJson())),
      };

  factory MultiSudokuGame.fromJson(Map<String, dynamic> json) {
    final rawCells = json['cells'] as Map<String, dynamic>;
    return MultiSudokuGame(
      mode: json['mode'] as String,
      overlaps: json['overlaps'] as int,
      title: json['title'] as String,
      difficulty: json['difficulty'] as String,
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      subgrids: (json['subgrids'] as List<dynamic>)
          .map((e) => SubgridOffset.fromJson(e as Map<String, dynamic>))
          .toList(),
      cells: rawCells.map(
        (k, v) =>
            MapEntry(k, MultiSudokuCell.fromJson(v as Map<String, dynamic>)),
      ),
    );
  }
}
