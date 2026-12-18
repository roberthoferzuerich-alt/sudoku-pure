<?php
declare(strict_types=1);

/**
 * Sudoku Pure – MySQL Booklet Sync API (PHP 8.x + PDO)
 * Endpunkte:
 *   GET    /api/booklets.php         -> Liste aller gesicherten Hefte + nächste Druck-Nr.
 *   POST   /api/booklets.php         -> Neues Heft sichern (vergibt atomar #001, #002, ...)
 *   DELETE /api/booklets.php?id=...  -> Heft löschen (per DB-ID oder print_no)
 */

header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

$configPath = __DIR__ . '/config.php';
if (!file_exists($configPath)) {
    http_response_code(503);
    echo json_encode([
        'ok' => false,
        'error' => 'api/config.php fehlt auf dem Server. Bitte config.example.php kopieren und MySQL-Daten eintragen.',
    ]);
    exit;
}

$cfg = require $configPath;

try {
    $dsn = sprintf(
        'mysql:host=%s;port=%d;dbname=%s;charset=%s',
        $cfg['host'] ?? '127.0.0.1',
        (int)($cfg['port'] ?? 3306),
        $cfg['dbname'] ?? '',
        $cfg['charset'] ?? 'utf8mb4'
    );
    $pdo = new PDO($dsn, (string)$cfg['user'], (string)$cfg['pass'], [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ]);

    // Tabelle bei Bedarf automatisch anlegen
    $pdo->exec(<<<SQL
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
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    SQL);
} catch (Throwable $e) {
    http_response_code(500);
    echo json_encode(['ok' => false, 'error' => 'DB-Verbindung fehlgeschlagen: ' . $e->getMessage()]);
    exit;
}

function rowToClientBooklet(array $row): array {
    $codes = json_decode((string)$row['codes_json'], true);
    if (!is_array($codes)) $codes = [];
    $dt = strtotime((string)$row['created_at']);
    return [
        'id'         => 'db_' . $row['id'],
        'dbId'       => (int)$row['id'],
        'printNo'    => (string)$row['print_no'],
        'title'      => (string)$row['title'],
        'paper'      => (string)$row['paper'],
        'perPage'    => (int)$row['per_page'],
        'difficulty' => (string)$row['difficulty'],
        'count'      => (int)$row['puzzle_count'],
        'mode'       => (string)$row['mode'],
        'overlaps'   => (int)$row['overlaps'],
        'codes'      => $codes,
        'savedAt'    => $dt ? date('d.m.Y, H:i', $dt) : (string)$row['created_at'],
    ];
}

function computeNextPrintNo(PDO $pdo): string {
    $maxId = (int)$pdo->query('SELECT COALESCE(MAX(id), 0) FROM sudoku_booklets')->fetchColumn();
    return '#' . str_pad((string)($maxId + 1), 3, '0', STR_PAD_LEFT);
}

$method = $_SERVER['REQUEST_METHOD'];

try {
    if ($method === 'GET') {
        $stmt = $pdo->query('SELECT * FROM sudoku_booklets ORDER BY id DESC LIMIT 100');
        $rows = $stmt->fetchAll();
        $booklets = array_map('rowToClientBooklet', $rows);
        echo json_encode([
            'ok' => true,
            'nextPrintNo' => computeNextPrintNo($pdo),
            'booklets' => $booklets,
        ]);
        exit;
    }

    if ($method === 'POST') {
        $raw = file_get_contents('php://input');
        $data = json_decode($raw ?: '{}', true);
        if (!is_array($data) || empty($data['codes']) || !is_array($data['codes'])) {
            http_response_code(400);
            echo json_encode(['ok' => false, 'error' => 'Ungültige Nutzdaten (codes fehlen).']);
            exit;
        }

        $title      = trim((string)($data['title'] ?? 'Sudoku Pure – Rätselheft'));
        $paper      = (string)($data['paper'] ?? 'a4-portrait');
        $perPage    = max(1, min(4, (int)($data['perPage'] ?? 1)));
        $difficulty = (string)($data['difficulty'] ?? 'Mittel');
        $count      = count($data['codes']);
        $mode       = (string)($data['mode'] ?? 'multi');
        $overlaps   = max(0, min(20, (int)($data['overlaps'] ?? 4)));
        $codesJson  = json_encode(array_values($data['codes']));

        $pdo->beginTransaction();
        $nextNo = computeNextPrintNo($pdo);
        // Falls printNo schon existiert (z. B. nach Löschung), hochzählen bis frei
        $checkStmt = $pdo->prepare('SELECT 1 FROM sudoku_booklets WHERE print_no = ?');
        $num = (int)ltrim($nextNo, '#');
        while (true) {
            $candidate = '#' . str_pad((string)$num, 3, '0', STR_PAD_LEFT);
            $checkStmt->execute([$candidate]);
            if (!$checkStmt->fetchColumn()) {
                $nextNo = $candidate;
                break;
            }
            $num++;
        }

        $ins = $pdo->prepare(<<<SQL
            INSERT INTO sudoku_booklets
              (print_no, title, paper, per_page, difficulty, puzzle_count, mode, overlaps, codes_json)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        SQL);
        $ins->execute([$nextNo, $title, $paper, $perPage, $difficulty, $count, $mode, $overlaps, $codesJson]);
        $newId = (int)$pdo->lastInsertId();
        $pdo->commit();

        $sel = $pdo->prepare('SELECT * FROM sudoku_booklets WHERE id = ?');
        $sel->execute([$newId]);
        $saved = rowToClientBooklet($sel->fetch());

        echo json_encode([
            'ok' => true,
            'booklet' => $saved,
            'nextPrintNo' => computeNextPrintNo($pdo),
        ]);
        exit;
    }

    if ($method === 'DELETE') {
        $idParam = trim((string)($_GET['id'] ?? ''));
        if ($idParam === '') {
            http_response_code(400);
            echo json_encode(['ok' => false, 'error' => 'Parameter id fehlt.']);
            exit;
        }
        if (str_starts_with($idParam, 'db_')) {
            $dbId = (int)substr($idParam, 3);
            $del = $pdo->prepare('DELETE FROM sudoku_booklets WHERE id = ?');
            $del->execute([$dbId]);
        } else {
            $del = $pdo->prepare('DELETE FROM sudoku_booklets WHERE print_no = ? OR id = ?');
            $del->execute([$idParam, (int)$idParam]);
        }
        echo json_encode(['ok' => true]);
        exit;
    }

    http_response_code(405);
    echo json_encode(['ok' => false, 'error' => 'Methode nicht erlaubt.']);
} catch (Throwable $e) {
    if ($pdo->inTransaction()) $pdo->rollBack();
    http_response_code(500);
    echo json_encode(['ok' => false, 'error' => $e->getMessage()]);
}
