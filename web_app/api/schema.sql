-- Sudoku Pure: MySQL-Tabelle für zentral synchronisierte Druck-Hefte
-- Einmalig in deiner bestehenden MySQL-Datenbank ausführen:

CREATE TABLE IF NOT EXISTS sudoku_booklets (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  print_no VARCHAR(16) NOT NULL,
  title VARCHAR(180) NOT NULL,
  paper VARCHAR(32) NOT NULL DEFAULT 'a4-portrait',
  per_page TINYINT UNSIGNED NOT NULL DEFAULT 1,
  difficulty VARCHAR(32) NOT NULL DEFAULT 'Mittel',
  puzzle_count TINYINT UNSIGNED NOT NULL DEFAULT 1,
  mode VARCHAR(16) NOT NULL DEFAULT 'multi',
  overlaps TINYINT UNSIGNED NOT NULL DEFAULT 4,
  codes_json LONGTEXT NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_print_no (print_no),
  KEY idx_created_at (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
