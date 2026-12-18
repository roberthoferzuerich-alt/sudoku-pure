class SudokuCell {
  final int? id;
  final int gameId;
  final int rowIndex;
  final int colIndex;
  final int actualValue; // Die richtige Lösung
  int? userValue; // Die Eingabe des Spielers
  bool isLocked; // Fest vorgegebene Zahl zu Beginn?
  List<int> notes; // Notizen für dieses Feld

  SudokuCell({
    this.id,
    required this.gameId,
    required this.rowIndex,
    required this.colIndex,
    required this.actualValue,
    this.userValue,
    this.isLocked = false,
    this.notes = const [],
  });

  // Konvertierung für SQLite (Map)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'game_id': gameId,
      'row_index': rowIndex,
      'col_index': colIndex,
      'actual_value': actualValue,
      'user_value': userValue,
      'is_locked': isLocked ? 1 : 0,
      'notes': notes.join(','), // Speichern als "1,2,5"
    };
  }

  // Erstellung aus SQLite-Daten
  factory SudokuCell.fromMap(Map<String, dynamic> map) {
    return SudokuCell(
      id: map['id'],
      gameId: map['game_id'],
      rowIndex: map['row_index'],
      colIndex: map['col_index'],
      actualValue: map['actual_value'],
      userValue: map['user_value'],
      isLocked: map['is_locked'] == 1,
      notes: map['notes'] != null && map['notes'].toString().isNotEmpty
          ? map['notes'].toString().split(',').map(int.parse).toList()
          : [],
    );
  }
}
