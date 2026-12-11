<?php
declare(strict_types=1);

// Database connection uses Railway DB_* variables when hosted and local defaults for development.
function database(): PDO
{
    static $pdo = null;
    if ($pdo instanceof PDO) {
        return $pdo;
    }

    $host = getenv('DB_HOST') ?: '127.0.0.1';
    $port = getenv('DB_PORT') ?: '3306';
    $name = getenv('DB_NAME') ?: 'fare_dispute_db';
    $user = getenv('DB_USER') ?: 'root';
    $password = getenv('DB_PASSWORD') ?: '';

    $pdo = new PDO(
        "mysql:host={$host};port={$port};dbname={$name};charset=utf8mb4",
        $user,
        $password,
        [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES => false,
        ]
    );

    return $pdo;
}

function start_session(): void
{
    if (session_status() === PHP_SESSION_ACTIVE) {
        return;
    }

    $forwardedProto = strtolower(trim(explode(',', (string)($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? ''))[0]));
    $https = (isset($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || $forwardedProto === 'https';
    session_set_cookie_params([
        'lifetime' => 0,
        'path' => '/',
        'secure' => $https,
        'httponly' => true,
        'samesite' => 'Lax',
    ]);
    session_start();
}

function json_response(array $payload, int $status = 200): never
{
    http_response_code($status);
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store');
    echo json_encode($payload, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function request_data(): array
{
    if (isset($_POST) && $_POST !== []) {
        return $_POST;
    }

    $raw = file_get_contents('php://input');
    if ($raw === false || $raw === '') {
        return [];
    }

    $decoded = json_decode($raw, true);
    if (!is_array($decoded)) {
        throw new InvalidArgumentException('Request body must be valid JSON.');
    }

    return $decoded;
}

function require_user(): array
{
    $user = $_SESSION['user'] ?? null;
    if (!is_array($user)) {
        json_response(['error' => 'Please sign in to continue.'], 401);
    }

    return $user;
}

function require_admin(): array
{
    $user = require_user();
    if (($user['role'] ?? '') !== 'Admin') {
        json_response(['error' => 'Administrator access is required.'], 403);
    }

    return $user;
}

function required_bd_phone(array $data, string $key = 'phone'): string
{
    $phone = required_string($data, $key, 15);
    if (!preg_match('/^01[3-9][0-9]{8}$/', $phone)) {
        throw new InvalidArgumentException('Enter a valid 11-digit Bangladesh mobile number starting with 013 to 019.');
    }

    return $phone;
}

function validated_password_pair(array $data): string
{
    $password = input_text($data['password'] ?? '', 'password');
    $length = mb_strlen($password, 'UTF-8');
    if ($length < 8 || $length > 64) {
        throw new InvalidArgumentException('Password must be between 8 and 64 characters.');
    }
    if (!preg_match('/[A-Z]/', $password) || !preg_match('/[a-z]/', $password)
        || !preg_match('/[0-9]/', $password) || !preg_match('/[^A-Za-z0-9]/', $password)) {
        throw new InvalidArgumentException('Use at least one uppercase letter, one lowercase letter, one number, and one special character.');
    }
    $confirmation = input_text($data['confirm_password'] ?? '', 'confirm_password');
    if ($confirmation === '' || !hash_equals($password, $confirmation)) {
        throw new InvalidArgumentException('The password and confirmation do not match.');
    }

    return $password;
}

function require_csrf(): void
{
    $expected = $_SESSION['csrf_token'] ?? '';
    $received = $_SERVER['HTTP_X_CSRF_TOKEN'] ?? '';
    if (!is_string($expected) || $expected === '' || !is_string($received) || !hash_equals($expected, $received)) {
        json_response(['error' => 'Your session expired. Refresh the page and try again.'], 419);
    }
}

function positive_int(mixed $value, string $field): int
{
    $validated = filter_var($value, FILTER_VALIDATE_INT);
    if ($validated === false || $validated < 1) {
        throw new InvalidArgumentException("{$field} must be a positive whole number.");
    }

    return $validated;
}

function input_text(mixed $value, string $field): string
{
    if (!is_string($value) && !is_int($value) && !is_float($value)) {
        throw new InvalidArgumentException("{$field} must be a text value.");
    }

    return (string)$value;
}

function required_string(array $data, string $key, int $maxLength): string
{
    $value = trim(input_text($data[$key] ?? '', $key));
    if ($value === '' || mb_strlen($value) > $maxLength) {
        throw new InvalidArgumentException("{$key} is required and must be at most {$maxLength} characters.");
    }

    return $value;
}

function optional_string(array $data, string $key, int $maxLength): ?string
{
    $value = trim(input_text($data[$key] ?? '', $key));
    if ($value === '') {
        return null;
    }
    if (mb_strlen($value) > $maxLength) {
        throw new InvalidArgumentException("{$key} must be at most {$maxLength} characters.");
    }

    return $value;
}

function valid_date(mixed $value, string $field, bool $nullable = false): ?string
{
    $date = trim(input_text($value ?? '', $field));
    if ($nullable && $date === '') {
        return null;
    }
    $parsed = DateTimeImmutable::createFromFormat('!Y-m-d', $date);
    if (!$parsed || $parsed->format('Y-m-d') !== $date) {
        throw new InvalidArgumentException("{$field} must be a valid date.");
    }

    return $date;
}

function scalar_money(mixed $value, string $field, bool $allowZero = false): string
{
    $number = filter_var(input_text($value ?? '', $field), FILTER_VALIDATE_FLOAT);
    if ($number === false || !is_finite((float)$number) || $number > 999999.99 || $number < 0
        || (!$allowZero && $number <= 0) || round((float)$number, 2) !== (float)$number) {
        $rule = $allowZero ? 'a non-negative amount with up to two decimals' : 'a positive amount with up to two decimals';
        throw new InvalidArgumentException("{$field} must be {$rule}.");
    }

    return number_format((float)$number, 2, '.', '');
}

function complaint_row(PDO $pdo, int $complaintId): ?array
{
    $stmt = $pdo->prepare(
        'SELECT c.complaint_id, c.tracking_number, c.passenger_id, c.bus_id, c.fare_id,
                c.journey_date, c.journey_time, c.amount_paid, c.description, c.status, c.filed_at,
                p.full_name AS passenger_name, p.email AS passenger_email,
                b.bus_number, b.bus_type, bo.operator_name, r.route_id, r.route_name,
                sf.stop_name AS boarding_stop, st.stop_name AS destination_stop,
                f.approved_fare, (c.amount_paid - f.approved_fare) AS fare_difference
         FROM COMPLAINT c
         JOIN `USER` p ON p.user_id = c.passenger_id
         JOIN BUS b ON b.bus_id = c.bus_id
         JOIN BUS_OPERATOR bo ON bo.operator_id = b.operator_id
         JOIN FARE f ON f.fare_id = c.fare_id
         JOIN ROUTE r ON r.route_id = f.route_id
         JOIN STOP sf ON sf.stop_id = f.from_stop_id
         JOIN STOP st ON st.stop_id = f.to_stop_id
         WHERE c.complaint_id = ?'
    );
    $stmt->execute([$complaintId]);
    $row = $stmt->fetch();

    return $row ?: null;
}

/**
 * Lock the ROUTE rows that protect fare-period writes.
 *
 * Call inside a transaction before checking for an overlapping fare. Route
 * IDs are locked in ascending order so moving a fare between routes has a
 * consistent lock order.
 */
function lock_fare_routes(PDO $pdo, array $routeIds): void
{
    if (!$pdo->inTransaction()) {
        throw new LogicException('Fare route locks require an active transaction.');
    }

    $routeIds = array_values(array_unique(array_map('intval', $routeIds)));
    sort($routeIds, SORT_NUMERIC);

    $statement = $pdo->prepare('SELECT route_id FROM ROUTE WHERE route_id = ? FOR UPDATE');
    foreach ($routeIds as $routeId) {
        if ($routeId < 1) {
            throw new InvalidArgumentException('A valid route is required for a fare record.');
        }

        $statement->execute([$routeId]);
        if ($statement->fetchColumn() === false) {
            throw new InvalidArgumentException('The selected route no longer exists.');
        }
    }
}

/**
 * Reject a fare period that overlaps another period for the same route segment.
 *
 * The locking read is deliberately performed in PHP, not a MySQL trigger.
 * This is where the route-row transaction lock is acquired before the query.
 */
function assert_fare_period_available(
    PDO $pdo,
    int $routeId,
    int $fromStopId,
    int $toStopId,
    string $effectiveFrom,
    ?string $effectiveTo,
    ?int $excludeFareId = null
): void {
    if (!$pdo->inTransaction()) {
        throw new LogicException('Fare-period validation requires an active transaction.');
    }

    $sql = 'SELECT fare_id
            FROM FARE
            WHERE route_id = ?
              AND from_stop_id = ?
              AND to_stop_id = ?
              AND (? IS NULL OR effective_from <= ?)
              AND (effective_to IS NULL OR effective_to >= ?)';
    $parameters = [
        $routeId,
        $fromStopId,
        $toStopId,
        $effectiveTo,
        $effectiveTo,
        $effectiveFrom,
    ];

    if ($excludeFareId !== null) {
        $sql .= ' AND fare_id <> ?';
        $parameters[] = $excludeFareId;
    }

    $sql .= ' LIMIT 1 FOR UPDATE';
    $statement = $pdo->prepare($sql);
    $statement->execute($parameters);

    if ($statement->fetchColumn() !== false) {
        throw new InvalidArgumentException(
            'Another fare already covers part of this validity period for the selected route segment.'
        );
    }
}
