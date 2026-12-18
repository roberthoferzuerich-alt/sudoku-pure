import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/sudoku_cell.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._init();
  static Database? _database;

  DatabaseService._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('sudoku.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
    CREATE TABLE games (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      difficulty TEXT,
      elapsed_time INTEGER,
      errors INTEGER, -- NEU: Hier speichern wir die Fehlanzahl
      status INTEGER,
      score INTEGER DEFAULT 0-- NEU: Hier speichern wir die Punktzahl
    )
  ''');

    await db.execute('''
      CREATE TABLE cells (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        game_id INTEGER,
        row_index INTEGER,
        col_index INTEGER,
        actual_value INTEGER,
        user_value INTEGER,
        is_locked INTEGER,
        notes TEXT
      )
    ''');
  }

  // Speichert ein komplettes neues Spiel
  Future<int> saveNewGame(String difficulty, List<SudokuCell> cells) async {
    final db = await instance.database;

    // 1. Game-Metadaten speichern
    int gameId = await db.insert('games', {
      'difficulty': difficulty,
      'elapsed_time': 0,
      'status': 0,
    });

    // 2. Alle 81 Zellen speichern (Batch für bessere Performance)
    Batch batch = db.batch();
    for (var cell in cells) {
      // Wir müssen die gameId im Model setzen, bevor wir toMap() rufen
      var cellMap = cell.toMap();
      cellMap['game_id'] = gameId;
      batch.insert('cells', cellMap);
    }
    await batch.commit(noResult: true);

    return gameId;
  }

  Future<void> updateFinalScore(int gameId, int finalScore) async {
    final db = await instance.database;
    await db.update(
      'games',
      {'score': finalScore},
      where: 'id = ?',
      whereArgs: [gameId],
    );
  }

  Future<Map<String, dynamic>?> loadActiveGameData() async {
    final db = await instance.database;

    // Suche nach einem Spiel, das noch nicht beendet ist (status = 0)
    final gameMaps = await db.query('games', where: 'status = 0', limit: 1);

    if (gameMaps.isEmpty) return null;

    final game = gameMaps.first;
    final int gameId = game['id'] as int;

    // Zellen laden
    final cellMaps = await db.query(
      'cells',
      where: 'game_id = ?',
      whereArgs: [gameId],
    );
    List<SudokuCell> cells = cellMaps
        .map((map) => SudokuCell.fromMap(map))
        .toList();

    return {
      'gameId': gameId,
      'cells': cells,
      'secondsElapsed': game['elapsed_time'] ?? 0,
      'errors':
          game['errors'] ??
          0, // Falls du 'errors' in der games-Tabelle ergänzt hast
    };
  }

  // Aktualisiert eine einzelne Zelle (wird bei jeder Eingabe gerufen)
  Future<void> updateCell(int gameId, int row, int col, int? value) async {
    final db = await instance.database;
    await db.update(
      'cells',
      {'user_value': value},
      where: 'game_id = ? AND row_index = ? AND col_index = ?',
      whereArgs: [gameId, row, col],
    );
  }

  // Lädt das letzte aktive Spiel
  Future<List<SudokuCell>?> loadActiveGame() async {
    final db = await instance.database;
    final gameMaps = await db.query('games', where: 'status = 0', limit: 1);

    if (gameMaps.isEmpty) return null;

    final int gameId = gameMaps.first['id'] as int;
    final cellMaps = await db.query(
      'cells',
      where: 'game_id = ?',
      whereArgs: [gameId],
    );

    return cellMaps.map((map) => SudokuCell.fromMap(map)).toList();
  }

  // lib/services/database_service.dart

  Future<Map<String, dynamic>> getGlobalStatistics() async {
    final db = await instance.database;

    // 1. Anzahl gewonnener Spiele (status = 1)
    final countResult = await db.rawQuery(
      'SELECT COUNT(*) as total FROM games WHERE status = 1',
    );

    // 2. Gesamtpunktzahl (hierfür müsstest du eine Spalte 'score' in der games-Tabelle haben)
    // Falls du noch keine Spalte hast, ist das ein guter Zeitpunkt für ein Upgrade!
    final scoreResult = await db.rawQuery(
      'SELECT SUM(score) as totalScore FROM games',
    );

    // 3. Bestzeit für "Mittel"
    final bestTimeResult = await db.rawQuery(
      'SELECT MIN(elapsed_time) as bestTime FROM games WHERE status = 1 AND difficulty = ?',
      ['Mittel'],
    );

    return {
      'wins': countResult.first['total'] ?? 0,
      'totalScore': scoreResult.first['totalScore'] ?? 0,
      'bestTimeMittel': bestTimeResult.first['bestTime'] ?? 0,
    };
  }

  Future<void> updateTime(int gameId, int seconds) async {
    final db = await instance.database;
    await db.update(
      'games',
      {'elapsed_time': seconds},
      where: 'id = ?',
      whereArgs: [gameId],
    );
  }

  // Methode zum Aktualisieren der Fehleranzahl
  Future<void> updateErrors(int gameId, int errors) async {
    final db = await instance.database;
    await db.update(
      'games',
      {'errors': errors},
      where: 'id = ?',
      whereArgs: [gameId],
    );
  }

  Future<void> completeGame(int gameId) async {
    final db = await instance.database;
    await db.update(
      'games',
      {'status': 1}, // Status 1 = Beendet / Gewonnen
      where: 'id = ?',
      whereArgs: [gameId],
    );
  }
}
