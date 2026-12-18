<?php
/**
 * Vorlage für deine MySQL-Zugangsdaten auf dem Raspberry Pi.
 * Auf dem Pi kopieren nach: /var/www/sudoku-pure/api/config.php
 * (config.php steht in .gitignore und wird niemals auf GitHub hochgeladen!)
 */
return [
    'host'    => '127.0.0.1',
    'port'    => 3306,
    'dbname'  => 'deine_datenbank',
    'user'    => 'dein_mysql_user',
    'pass'    => 'dein_mysql_passwort',
    'charset' => 'utf8mb4',
];
