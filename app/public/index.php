<?php
// Page de démonstration : montre quel serveur web a répondu et si la base est joignable.
// Elle remplace l'application PHP du projet, qui n'est pas publiée dans ce dépôt.
declare(strict_types=1);

header('Content-Type: text/html; charset=utf-8');
$node = getenv('NODE_NAME') ?: 'inconnu';
$db = ['ok' => false, 'visits' => 0, 'error' => null];

try {
    $pdo = new PDO(
        sprintf('mysql:host=%s;dbname=%s;charset=utf8mb4', getenv('DB_HOST'), getenv('DB_NAME')),
        (string) getenv('DB_USER'),
        (string) getenv('DB_PASS'),
        [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_TIMEOUT => 3]
    );
    $pdo->prepare('INSERT INTO visits (node) VALUES (?)')->execute([$node]);
    $db['visits'] = (int) $pdo->query('SELECT COUNT(*) FROM visits')->fetchColumn();
    $db['ok'] = true;
} catch (PDOException $e) {
    error_log('connexion base impossible : ' . $e->getMessage());
    $db['error'] = 'base injoignable';
}

$proto = $_SERVER['HTTP_X_FORWARDED_PROTO'] ?? 'http';
$h = static fn (string $s): string => htmlspecialchars($s, ENT_QUOTES, 'UTF-8');
?>
<!doctype html>
<html lang="fr">
<head><meta charset="utf-8"><title>Labo web</title></head>
<body>
  <h1>Labo web</h1>
  <ul>
    <li>Serveur web : <strong><?= $h($node) ?></strong></li>
    <li>Protocole vu par le client : <?= $h($proto) ?></li>
    <li>Base de données : <?= $db['ok'] ? 'joignable, ' . $db['visits'] . ' visites enregistrées' : $h((string) $db['error']) ?></li>
  </ul>
</body>
</html>
