<?php
declare(strict_types=1);

require_once __DIR__ . '/../src/bootstrap.php';

if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit;
}

$name = trim((string)readline('Administrator full name: '));
$email = strtolower(trim((string)readline('Administrator email: ')));
$phone = trim((string)readline('Administrator phone number: '));
$password = (string)readline('New password (10+ characters): ');

if ($name === '' || mb_strlen($name) > 100 || filter_var($email, FILTER_VALIDATE_EMAIL) === false
    || !preg_match('/^\\+?[0-9]{7,15}$/', $phone)
    || strlen($password) < 10 || strlen($password) > 200) {
    fwrite(STDERR, "A valid name, email, phone number (7 to 15 digits), and password of at least 10 characters are required.\n");
    exit(1);
}

$pdo = database();
$find = $pdo->prepare('SELECT user_id FROM `USER` WHERE email = ?');
$find->execute([$email]);
$userId = $find->fetchColumn();
$hash = password_hash($password, PASSWORD_DEFAULT);

if ($userId) {
    $update = $pdo->prepare(
        "UPDATE `USER` SET full_name = ?, password_hash = ?, phone = ?, role = 'Admin' WHERE user_id = ?"
    );
    $update->execute([$name, $hash, $phone, (int)$userId]);
    fwrite(STDOUT, "Existing account promoted to Admin and password updated.\n");
} else {
    $create = $pdo->prepare(
        "INSERT INTO `USER` (full_name, email, password_hash, phone, role) VALUES (?, ?, ?, ?, 'Admin')"
    );
    $create->execute([$name, $email, $hash, $phone]);
    fwrite(STDOUT, "Administrator account created.\n");
}
