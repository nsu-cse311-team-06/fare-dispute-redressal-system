<?php
declare(strict_types=1);

require_once __DIR__ . '/../src/bootstrap.php';

start_session();
if (!isset($_SESSION['csrf_token']) || !is_string($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$method = strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET');
$path = trim((string)($_GET['path'] ?? ''), '/');
$segments = $path === '' ? [] : array_map('rawurldecode', explode('/', $path));

$catalogueResources = ['routes', 'stops', 'fares'];
$publicPagesOrigin = 'https://nsu-cse311-team-06.github.io';
$requestOrigin = (string)($_SERVER['HTTP_ORIGIN'] ?? '');

if ($method === 'GET' && in_array($path, $catalogueResources, true)) {
    header('Cache-Control: no-store, max-age=0');
}

if ($requestOrigin === $publicPagesOrigin && in_array($path, $catalogueResources, true)) {
    header('Access-Control-Allow-Origin: ' . $publicPagesOrigin);
    header('Access-Control-Allow-Methods: GET, OPTIONS');
    header('Access-Control-Allow-Headers: Accept, Cache-Control, Pragma');
    header('Access-Control-Max-Age: 600');
    header('Vary: Origin');

    if ($method === 'OPTIONS') {
        http_response_code(204);
        exit;
    }
}

$pdo = null;

try {
    if ($method === 'GET' && $segments === ['me']) {
        json_response([
            'user' => $_SESSION['user'] ?? null,
            'csrfToken' => $_SESSION['csrf_token'],
        ]);
    }

    if ($method === 'POST' && $segments === ['auth', 'register']) {
        require_csrf();
        $data = request_data();
        $name = required_string($data, 'full_name', 100);
        $email = filter_var(trim(input_text($data['email'] ?? '', 'email')), FILTER_VALIDATE_EMAIL);
        $phone = required_bd_phone($data);
        $password = validated_password_pair($data);
        if ($email === false || mb_strlen($email) > 100) {
            throw new InvalidArgumentException('Enter a valid email address.');
        }
        $email = strtolower($email);
        if (!preg_match('/^01[3-9][0-9]{8}$/', $phone)) {
            throw new InvalidArgumentException('Enter a valid 11-digit Bangladesh mobile number starting with 013 to 019.');
        }
        $pdo = database();
        $existingEmail = $pdo->prepare('SELECT user_id FROM `USER` WHERE email = ? LIMIT 1');
        $existingEmail->execute([$email]);
        if ($existingEmail->fetchColumn() !== false) {
            json_response([
                'error' => 'This email is already registered. Please sign in or use a different email address.',
            ], 409);
        }
        $stmt = $pdo->prepare(
            "INSERT INTO `USER` (full_name, email, password_hash, phone, role)
             VALUES (?, ?, ?, ?, 'Passenger')"
        );
        $stmt->execute([
            $name,
            $email,
            password_hash($password, PASSWORD_DEFAULT),
            $phone,
        ]);
        session_regenerate_id(true);
        $_SESSION['user'] = [
            'user_id' => (int)$pdo->lastInsertId(),
            'full_name' => $name,
            'email' => $email,
            'role' => 'Passenger',
        ];
        $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
        json_response(['user' => $_SESSION['user'], 'csrfToken' => $_SESSION['csrf_token']], 201);
    }

    if ($method === 'POST' && $segments === ['auth', 'login']) {
        require_csrf();
        $data = request_data();
        $email = filter_var(trim(input_text($data['email'] ?? '', 'email')), FILTER_VALIDATE_EMAIL);
        $password = input_text($data['password'] ?? '', 'password');
        if ($email === false || $password === '') {
            throw new InvalidArgumentException('Enter your email and password.');
        }

        $pdo = database();
        $stmt = $pdo->prepare(
            'SELECT user_id, full_name, email, password_hash, role FROM `USER` WHERE email = ?'
        );
        $stmt->execute([strtolower($email)]);
        $row = $stmt->fetch();
        if (!$row || !password_verify($password, $row['password_hash'])) {
            json_response(['error' => 'Email or password is incorrect.'], 401);
        }

        session_regenerate_id(true);
        $_SESSION['user'] = [
            'user_id' => (int)$row['user_id'],
            'full_name' => $row['full_name'],
            'email' => $row['email'],
            'role' => $row['role'],
        ];
        $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
        json_response(['user' => $_SESSION['user'], 'csrfToken' => $_SESSION['csrf_token']]);
    }

    if ($method === 'POST' && $segments === ['auth', 'logout']) {
        require_csrf();
        $_SESSION = [];
        session_regenerate_id(true);
        $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
        json_response(['user' => null, 'csrfToken' => $_SESSION['csrf_token']]);
    }

    if ($method === 'GET' && $segments === ['route-stops']) {
        $pdo = database();
        $rows = $pdo->query(
            'SELECT r.route_id, r.route_name, rs.stop_order, s.stop_id, s.stop_name
             FROM ROUTE_STOP rs
             JOIN ROUTE r ON r.route_id = rs.route_id
             JOIN STOP s ON s.stop_id = rs.stop_id
             ORDER BY r.route_name, rs.stop_order'
        )->fetchAll();
        json_response(['items' => $rows]);
    }

    if ($method === 'GET' && $segments === ['routes']) {
        $pdo = database();
        $rows = $pdo->query(
            'SELECT r.route_id, r.route_name, r.origin, r.destination
             FROM ROUTE r
             WHERE (SELECT COUNT(DISTINCT rs.stop_id) FROM ROUTE_STOP rs WHERE rs.route_id = r.route_id) >= 2
               AND NOT EXISTS (
                 SELECT 1
                 FROM ROUTE_STOP a
                 JOIN ROUTE_STOP b ON b.route_id = a.route_id AND b.stop_order > a.stop_order
                 WHERE a.route_id = r.route_id
                   AND NOT EXISTS (
                     SELECT 1 FROM FARE f
                     WHERE f.route_id = a.route_id
                       AND f.from_stop_id = a.stop_id
                       AND f.to_stop_id = b.stop_id
                       AND f.effective_from <= CURDATE()
                       AND (f.effective_to IS NULL OR f.effective_to >= CURDATE())
                   )
               )
             ORDER BY r.route_name'
        )->fetchAll();
        json_response(['items' => $rows]);
    }

    if ($method === 'GET' && $segments === ['stops']) {
        $pdo = database();
        $rows = $pdo->query('SELECT stop_id, stop_name, area FROM STOP ORDER BY stop_name')->fetchAll();
        json_response(['items' => $rows]);
    }

    if ($method === 'GET' && $segments === ['buses']) {
        $pdo = database();
        $rows = $pdo->query(
            'SELECT b.bus_id, b.operator_id, b.bus_number, b.bus_type, bo.operator_name
             FROM BUS b JOIN BUS_OPERATOR bo ON bo.operator_id = b.operator_id
             ORDER BY bo.operator_name, b.bus_number, b.bus_id'
        )->fetchAll();
        json_response(['items' => $rows]);
    }

    if ($method === 'GET' && $segments === ['fares']) {
        $pdo = database();
        $routeId = isset($_GET['route_id']) && $_GET['route_id'] !== ''
            ? positive_int($_GET['route_id'], 'route_id')
            : null;
        $sql = 'SELECT f.fare_id, f.route_id, r.route_name, f.from_stop_id, f.to_stop_id,
                       sf.stop_name AS boarding_stop, st.stop_name AS destination_stop,
                       f.approved_fare, f.effective_from, f.effective_to
                FROM FARE f
                JOIN ROUTE r ON r.route_id = f.route_id
                JOIN STOP sf ON sf.stop_id = f.from_stop_id
                JOIN STOP st ON st.stop_id = f.to_stop_id
                WHERE f.effective_from <= CURDATE()
                  AND (f.effective_to IS NULL OR f.effective_to >= CURDATE())';
        $params = [];
        if ($routeId !== null) {
            $sql .= ' AND f.route_id = ?';
            $params[] = $routeId;
        } else {
            // Evaluate route completeness once across ordered stop pairs instead of
            // re-running correlated completeness checks for every fare row.
            $sql = 'WITH route_stop_summary AS (
                        SELECT route_id,
                               COUNT(DISTINCT stop_id) AS stop_count,
                               MIN(stop_order) AS first_order,
                               MAX(stop_order) AS last_order
                        FROM ROUTE_STOP
                        GROUP BY route_id
                    ),
                    route_pair_coverage AS (
                        SELECT a.route_id,
                               COUNT(DISTINCT CONCAT(a.stop_id, \' : \' , b.stop_id)) AS required_pair_count,
                               COUNT(DISTINCT CASE
                                   WHEN active_fare.fare_id IS NOT NULL
                                   THEN CONCAT(a.stop_id, \' : \' , b.stop_id)
                               END) AS active_pair_count
                        FROM ROUTE_STOP a
                        JOIN ROUTE_STOP b
                          ON b.route_id = a.route_id
                         AND b.stop_order > a.stop_order
                        LEFT JOIN FARE active_fare
                          ON active_fare.route_id = a.route_id
                         AND active_fare.from_stop_id = a.stop_id
                         AND active_fare.to_stop_id = b.stop_id
                         AND active_fare.effective_from <= CURDATE()
                         AND (active_fare.effective_to IS NULL OR active_fare.effective_to >= CURDATE())
                        GROUP BY a.route_id
                    )
                    SELECT f.fare_id, f.route_id, r.route_name, f.from_stop_id, f.to_stop_id,
                           sf.stop_name AS boarding_stop, st.stop_name AS destination_stop,
                           f.approved_fare, f.effective_from, f.effective_to
                    FROM FARE f
                    JOIN ROUTE r ON r.route_id = f.route_id
                    JOIN STOP sf ON sf.stop_id = f.from_stop_id
                    JOIN STOP st ON st.stop_id = f.to_stop_id
                    JOIN route_stop_summary rss
                      ON rss.route_id = f.route_id
                     AND rss.stop_count >= 2
                    JOIN route_pair_coverage rpc
                      ON rpc.route_id = f.route_id
                     AND rpc.required_pair_count = rpc.active_pair_count
                    JOIN ROUTE_STOP first_stop
                      ON first_stop.route_id = f.route_id
                     AND first_stop.stop_order = rss.first_order
                     AND first_stop.stop_id = f.from_stop_id
                    JOIN ROUTE_STOP last_stop
                      ON last_stop.route_id = f.route_id
                     AND last_stop.stop_order = rss.last_order
                     AND last_stop.stop_id = f.to_stop_id
                    WHERE f.effective_from <= CURDATE()
                      AND (f.effective_to IS NULL OR f.effective_to >= CURDATE())';
        }
        $sql .= ' ORDER BY r.route_name, f.effective_from DESC';
        $statement = $pdo->prepare($sql);
        $statement->execute($params);
        json_response(['items' => $statement->fetchAll()]);
    }

    if ($method === 'GET' && $segments === ['lookup']) {
        $routeId = positive_int($_GET['route_id'] ?? null, 'route_id');
        $fromStopId = positive_int($_GET['from_stop_id'] ?? null, 'from_stop_id');
        $toStopId = positive_int($_GET['to_stop_id'] ?? null, 'to_stop_id');
        $date = valid_date($_GET['journey_date'] ?? date('Y-m-d'), 'journey_date');
        if ($fromStopId === $toStopId) {
            throw new InvalidArgumentException('Choose two different stops.');
        }
        $pdo = database();
        $sequence = $pdo->prepare(
            'SELECT boarding.stop_order AS boarding_order, destination.stop_order AS destination_order
             FROM ROUTE_STOP boarding
             JOIN ROUTE_STOP destination ON destination.route_id = boarding.route_id
             WHERE boarding.route_id = ? AND boarding.stop_id = ? AND destination.stop_id = ?'
        );
        $sequence->execute([$routeId, $fromStopId, $toStopId]);
        $orderedStops = $sequence->fetch();
        if (!$orderedStops || (int) $orderedStops['destination_order'] <= (int) $orderedStops['boarding_order']) {
            throw new InvalidArgumentException('Choose a destination stop that comes after the boarding stop on this route.');
        }
        $statement = $pdo->prepare(
            'SELECT f.fare_id, r.route_name, sf.stop_name AS boarding_stop,
                    st.stop_name AS destination_stop, f.approved_fare,
                    f.effective_from, f.effective_to
             FROM FARE f
             JOIN ROUTE r ON r.route_id = f.route_id
             JOIN STOP sf ON sf.stop_id = f.from_stop_id
             JOIN STOP st ON st.stop_id = f.to_stop_id
             WHERE f.route_id = ? AND f.from_stop_id = ? AND f.to_stop_id = ?
               AND f.effective_from <= ? AND (f.effective_to IS NULL OR f.effective_to >= ?)
             ORDER BY f.effective_from DESC'
        );
        $statement->execute([$routeId, $fromStopId, $toStopId, $date, $date]);
        json_response(['items' => $statement->fetchAll()]);
    }

    if ($method === 'GET' && $segments === ['track']) {
        $tracking = strtoupper(trim(input_text($_GET['tracking_number'] ?? '', 'tracking_number')));
        $email = filter_var(trim(input_text($_GET['email'] ?? '', 'email')), FILTER_VALIDATE_EMAIL);
        if ($tracking === '' || $email === false) {
            throw new InvalidArgumentException('Enter the tracking number and the passenger email used to file it.');
        }
        $pdo = database();
        $statement = $pdo->prepare(
            'SELECT c.tracking_number, c.status, c.journey_date, c.filed_at,
                    r.route_name, sf.stop_name AS boarding_stop, st.stop_name AS destination_stop
             FROM COMPLAINT c
             JOIN `USER` p ON p.user_id = c.passenger_id
             JOIN FARE f ON f.fare_id = c.fare_id
             JOIN ROUTE r ON r.route_id = f.route_id
             JOIN STOP sf ON sf.stop_id = f.from_stop_id
             JOIN STOP st ON st.stop_id = f.to_stop_id
             WHERE c.tracking_number = ? AND LOWER(p.email) = LOWER(?)'
        );
        $statement->execute([$tracking, $email]);
        $case = $statement->fetch();
        if (!$case) {
            json_response(['error' => 'No complaint matches those details.'], 404);
        }
        json_response(['item' => $case]);
    }

    if ($method === 'GET' && $segments === ['complaints']) {
        $user = require_user();
        $pdo = database();
        if ($user['role'] === 'Admin') {
            $statement = $pdo->query(
                'SELECT v.*, b.bus_number, b.bus_type
                 FROM v_complaint_details v
                 JOIN COMPLAINT c ON c.complaint_id = v.complaint_id
                 JOIN BUS b ON b.bus_id = c.bus_id
                 ORDER BY v.filed_at DESC, v.complaint_id DESC'
            );
        } else {
            $statement = $pdo->prepare(
                'SELECT v.*, b.bus_number, b.bus_type
                 FROM v_complaint_details v
                 JOIN COMPLAINT c ON c.complaint_id = v.complaint_id
                 JOIN BUS b ON b.bus_id = c.bus_id
                 WHERE c.passenger_id = ?
                 ORDER BY v.filed_at DESC, v.complaint_id DESC'
            );
            $statement->execute([$user['user_id']]);
        }
        $items = $statement->fetchAll();
        if ($items !== []) {
            $ids = array_map(static fn(array $item): int => (int)$item['complaint_id'], $items);
            $placeholders = implode(',', array_fill(0, count($ids), '?'));
            $photos = $pdo->prepare(
                "SELECT photo_id, complaint_id, file_path, uploaded_at
                 FROM COMPLAINT_PHOTO WHERE complaint_id IN ({$placeholders}) ORDER BY photo_id"
            );
            $photos->execute($ids);
            $byComplaint = [];
            foreach ($photos->fetchAll() as $photo) {
                $byComplaint[(int)$photo['complaint_id']][] = $photo;
            }
            foreach ($items as &$item) {
                $item['photos'] = $byComplaint[(int)$item['complaint_id']] ?? [];
            }
            unset($item);
        }
        json_response(['items' => $items]);
    }

    if ($method === 'GET' && ($segments[0] ?? '') === 'complaints'
        && isset($segments[1]) && ctype_digit($segments[1]) && count($segments) === 2) {
        $user = require_user();
        $pdo = database();
        $item = complaint_row($pdo, (int)$segments[1]);
        if (!$item || ($user['role'] !== 'Admin' && (int)$item['passenger_id'] !== (int)$user['user_id'])) {
            json_response(['error' => 'Complaint not found.'], 404);
        }
        $photos = $pdo->prepare(
            'SELECT photo_id, file_path, uploaded_at FROM COMPLAINT_PHOTO
             WHERE complaint_id = ? ORDER BY photo_id'
        );
        $photos->execute([(int)$segments[1]]);
        $item['photos'] = $photos->fetchAll();
        json_response(['item' => $item]);
    }

    if ($method === 'GET' && ($segments[0] ?? '') === 'photos' && isset($segments[1]) && ctype_digit($segments[1])) {
        $user = require_user();
        $pdo = database();
        $statement = $pdo->prepare(
            'SELECT cp.file_path, c.passenger_id
             FROM COMPLAINT_PHOTO cp
             JOIN COMPLAINT c ON c.complaint_id = cp.complaint_id
             WHERE cp.photo_id = ?'
        );
        $statement->execute([(int)$segments[1]]);
        $photo = $statement->fetch();
        if (!$photo || ($user['role'] !== 'Admin' && (int)$photo['passenger_id'] !== (int)$user['user_id'])) {
            json_response(['error' => 'Photo not found.'], 404);
        }
        $file = __DIR__ . '/../storage/uploads/' . basename($photo['file_path']);
        if (!is_file($file)) {
            json_response(['error' => 'The evidence file is missing from this server.'], 404);
        }
        $mime = (new finfo(FILEINFO_MIME_TYPE))->file($file);
        if (!in_array($mime, ['image/jpeg', 'image/png', 'image/webp'], true)) {
            json_response(['error' => 'Unsupported evidence image.'], 415);
        }
        header('Content-Type: ' . $mime);
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }

    if ($method === 'DELETE' && ($segments[0] ?? '') === 'photos' && isset($segments[1]) && ctype_digit($segments[1])) {
        require_csrf();
        $user = require_user();
        if ($user['role'] === 'Admin') {
            json_response(['error' => 'Administrators can view complaint evidence but cannot delete it.'], 403);
        }
        $pdo = database();
        $statement = $pdo->prepare(
            'SELECT cp.photo_id, cp.file_path, c.passenger_id
             FROM COMPLAINT_PHOTO cp
             JOIN COMPLAINT c ON c.complaint_id = cp.complaint_id
             WHERE cp.photo_id = ?'
        );
        $statement->execute([(int)$segments[1]]);
        $photo = $statement->fetch();
        if (!$photo || (int)$photo['passenger_id'] !== (int)$user['user_id']) {
            json_response(['error' => 'Photo not found.'], 404);
        }
        $delete = $pdo->prepare('DELETE FROM COMPLAINT_PHOTO WHERE photo_id = ?');
        $delete->execute([(int)$photo['photo_id']]);
        $file = __DIR__ . '/../storage/uploads/' . basename($photo['file_path']);
        if (is_file($file) && !unlink($file)) {
            error_log('[fare-dispute] Could not remove deleted evidence file ' . $photo['file_path']);
        }
        json_response(['deleted' => true]);
    }

    if ($method === 'POST' && $segments === ['complaints']) {
        require_csrf();
        $user = require_user();
        if ($user['role'] !== 'Passenger') {
            json_response(['error' => 'Only passenger accounts can file a complaint.'], 403);
        }
        $data = request_data();
        $busId = positive_int($data['bus_id'] ?? null, 'bus_id');
        $fareId = positive_int($data['fare_id'] ?? null, 'fare_id');
        $journeyDate = valid_date($data['journey_date'] ?? null, 'journey_date');
        $journeyTime = trim(input_text($data['journey_time'] ?? '', 'journey_time'));
        if ($journeyTime !== '' && !preg_match('/^(?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d)?$/', $journeyTime)) {
            throw new InvalidArgumentException('journey_time must be a valid time.');
        }
        $amountPaid = scalar_money($data['amount_paid'] ?? null, 'amount_paid');
        $description = optional_string($data, 'description', 2000);
        $pdo = database();
        $statement = $pdo->prepare(
            'INSERT INTO COMPLAINT
                (passenger_id, bus_id, fare_id, journey_date, journey_time, amount_paid, description)
             VALUES (?, ?, ?, ?, ?, ?, ?)'
        );
        $statement->execute([
            $user['user_id'],
            $busId,
            $fareId,
            $journeyDate,
            $journeyTime === '' ? null : $journeyTime,
            $amountPaid,
            $description,
        ]);
        $complaintId = (int)$pdo->lastInsertId();
        $complaint = complaint_row($pdo, $complaintId);
        json_response(['item' => $complaint], 201);
    }

    if ($method === 'POST' && ($segments[0] ?? '') === 'complaints'
        && isset($segments[1], $segments[2]) && ctype_digit($segments[1]) && $segments[2] === 'photos') {
        require_csrf();
        $user = require_user();
        if ($user['role'] === 'Admin') {
            json_response(['error' => 'Administrators can view complaint evidence but cannot upload it.'], 403);
        }
        $pdo = database();
        $complaint = complaint_row($pdo, (int)$segments[1]);
        if (!$complaint || (int)$complaint['passenger_id'] !== (int)$user['user_id']) {
            json_response(['error' => 'Complaint not found.'], 404);
        }
        $upload = $_FILES['photo'] ?? null;
        if (!is_array($upload) || (int)($upload['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_OK) {
            throw new InvalidArgumentException('Choose a JPEG, PNG, or WebP image that is 5 MB or smaller.');
        }
        if ((int)$upload['size'] > 5 * 1024 * 1024 || !is_uploaded_file((string)$upload['tmp_name'])) {
            throw new InvalidArgumentException('Evidence images must be 5 MB or smaller.');
        }
        $mime = (new finfo(FILEINFO_MIME_TYPE))->file((string)$upload['tmp_name']);
        $extensions = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'];
        if (!isset($extensions[$mime]) || @getimagesize((string)$upload['tmp_name']) === false) {
            throw new InvalidArgumentException('Evidence must be a JPEG, PNG, or WebP image.');
        }
        $directory = __DIR__ . '/../storage/uploads';
        if (!is_dir($directory) && !mkdir($directory, 0700, true) && !is_dir($directory)) {
            throw new RuntimeException('Could not create the evidence storage folder.');
        }
        $filename = bin2hex(random_bytes(16)) . '.' . $extensions[$mime];
        $destination = $directory . DIRECTORY_SEPARATOR . $filename;
        if (!move_uploaded_file((string)$upload['tmp_name'], $destination)) {
            throw new RuntimeException('Could not store the evidence image.');
        }
        try {
            $statement = $pdo->prepare(
                'INSERT INTO COMPLAINT_PHOTO (complaint_id, file_path) VALUES (?, ?)'
            );
            $statement->execute([(int)$segments[1], $filename]);
        } catch (Throwable $exception) {
            if (is_file($destination)) {
                unlink($destination);
            }
            throw $exception;
        }
        json_response(['photo_id' => (int)$pdo->lastInsertId()], 201);
    }

    if (($segments[0] ?? '') === 'complaints' && isset($segments[1]) && ctype_digit($segments[1])) {
        $complaintId = positive_int($segments[1], 'complaint_id');
        $pdo = database();
        $user = require_user();
        $existing = complaint_row($pdo, $complaintId);
        if (!$existing || ($user['role'] !== 'Admin' && (int)$existing['passenger_id'] !== (int)$user['user_id'])) {
            json_response(['error' => 'Complaint not found.'], 404);
        }

        if ($method === 'PUT' && count($segments) === 2) {
            require_csrf();
            if ($user['role'] === 'Admin') {
                json_response(['error' => 'Administrators cannot edit passenger complaints. Use Review to record a decision.'], 403);
            }
            if (in_array($existing['status'], ['Resolved', 'Rejected'], true)) {
                json_response(['error' => 'This complaint is closed and can no longer be edited.'], 409);
            }
            $data = request_data();
            $busId = positive_int($data['bus_id'] ?? null, 'bus_id');
            $fareId = positive_int($data['fare_id'] ?? null, 'fare_id');
            $journeyDate = valid_date($data['journey_date'] ?? null, 'journey_date');
            $journeyTime = trim(input_text($data['journey_time'] ?? '', 'journey_time'));
            if ($journeyTime !== '' && !preg_match('/^(?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d)?$/', $journeyTime)) {
                throw new InvalidArgumentException('journey_time must be a valid time.');
            }
            $statement = $pdo->prepare(
                'UPDATE COMPLAINT
                 SET bus_id = ?, fare_id = ?, journey_date = ?, journey_time = ?, amount_paid = ?, description = ?
                 WHERE complaint_id = ?'
            );
            $statement->execute([
                $busId,
                $fareId,
                $journeyDate,
                $journeyTime === '' ? null : $journeyTime,
                scalar_money($data['amount_paid'] ?? null, 'amount_paid'),
                optional_string($data, 'description', 2000),
                $complaintId,
            ]);
            json_response(['item' => complaint_row($pdo, $complaintId)]);
        }

        if ($method === 'DELETE' && count($segments) === 2) {
            require_csrf();
            if ($user['role'] === 'Admin') {
                json_response(['error' => 'Administrators cannot delete passenger complaints. Use Review to record a decision.'], 403);
            }
            if (in_array($existing['status'], ['Resolved', 'Rejected'], true)) {
                json_response(['error' => 'This complaint is closed and can no longer be deleted.'], 409);
            }
            $photoPaths = $pdo->prepare(
                'SELECT file_path FROM COMPLAINT_PHOTO WHERE complaint_id = ?'
            );
            $photoPaths->execute([$complaintId]);
            $files = $photoPaths->fetchAll(PDO::FETCH_COLUMN);
            $delete = $pdo->prepare('DELETE FROM COMPLAINT WHERE complaint_id = ?');
            $delete->execute([$complaintId]);
            foreach ($files as $filename) {
                $file = __DIR__ . '/../storage/uploads/' . basename((string)$filename);
                if (is_file($file) && !unlink($file)) {
                    error_log('[fare-dispute] Could not remove deleted complaint evidence file ' . $filename);
                }
            }
            json_response(['deleted' => true]);
        }
    }

    if ($method === 'GET' && $segments === ['reviews']) {
        require_admin();
        $pdo = database();
        $rows = $pdo->query(
            'SELECT cr.review_id, cr.complaint_id, cr.admin_id, cr.decision, cr.remarks, cr.reviewed_at,
                    c.tracking_number, u.full_name AS admin_name
             FROM COMPLAINT_REVIEW cr
             JOIN COMPLAINT c ON c.complaint_id = cr.complaint_id
             JOIN `USER` u ON u.user_id = cr.admin_id
             ORDER BY cr.reviewed_at DESC, cr.review_id DESC'
        )->fetchAll();
        json_response(['items' => $rows]);
    }

    if ($method === 'POST' && $segments === ['reviews']) {
        require_csrf();
        $admin = require_admin();
        $data = request_data();
        $complaintId = positive_int($data['complaint_id'] ?? null, 'complaint_id');
        $decision = input_text($data['decision'] ?? '', 'decision');
        if (!in_array($decision, ['Under Review', 'Resolved', 'Rejected'], true)) {
            throw new InvalidArgumentException('Choose a valid review decision.');
        }
        $remarks = optional_string($data, 'remarks', 2000);
        $pdo = database();
        $statement = $pdo->prepare(
            'INSERT INTO COMPLAINT_REVIEW (complaint_id, admin_id, decision, remarks)
             VALUES (?, ?, ?, ?)'
        );
        $statement->execute([$complaintId, $admin['user_id'], $decision, $remarks]);
        json_response(['item' => ['review_id' => (int)$pdo->lastInsertId()]], 201);
    }

    if ($method === 'GET' && ($segments[0] ?? '') === 'manage'
        && in_array($segments[1] ?? '', ['route-reports', 'operator-reports'], true)) {
        require_admin();
        $pdo = database();
        $report = $segments[1] === 'route-reports'
            ? $pdo->query(
                'SELECT route_name, total_complaints, avg_overcharge
                 FROM v_route_disputes ORDER BY total_complaints DESC, avg_overcharge DESC'
            )
            : $pdo->query(
                'SELECT operator_name, operator_status, total_complaints, total_overcharge
                 FROM v_operator_complaints ORDER BY total_complaints DESC, total_overcharge DESC'
            );
        json_response(['items' => $report->fetchAll()]);
    }

    $resourceNames = ['operators', 'routes', 'stops', 'buses', 'fares', 'route-stops'];
    if (($segments[0] ?? '') === 'manage' && isset($segments[1]) && in_array($segments[1], $resourceNames, true)) {
        require_admin();
        $pdo = database();
        $resource = $segments[1];
        $id = $segments[2] ?? null;
        if (count($segments) > 3 || ($id !== null && !ctype_digit($id))) {
            json_response(['error' => 'That resource was not found.'], 404);
        }

        $queries = [
            'operators' => 'SELECT bo.*, COUNT(DISTINCT b.bus_id) AS bus_count
                            FROM BUS_OPERATOR bo LEFT JOIN BUS b ON b.operator_id = bo.operator_id
                            GROUP BY bo.operator_id ORDER BY bo.operator_name',
            'routes' => 'SELECT route_summary.*,
                         CASE WHEN route_summary.stop_count >= 2 AND route_summary.missing_pair_count = 0
                              THEN "Ready" ELSE "Draft" END AS readiness
                         FROM (
                           SELECT r.route_id, r.route_name, r.origin, r.destination,
                                  COUNT(DISTINCT rs.stop_id) AS stop_count,
                                  (SELECT COUNT(DISTINCT f.from_stop_id, f.to_stop_id)
                                   FROM FARE f WHERE f.route_id = r.route_id
                                     AND f.effective_from <= CURDATE()
                                     AND (f.effective_to IS NULL OR f.effective_to >= CURDATE())) AS active_fare_count,
                                  (COUNT(DISTINCT rs.stop_id) * (COUNT(DISTINCT rs.stop_id) - 1) / 2) AS required_fare_count,
                                  (SELECT COUNT(*)
                                   FROM ROUTE_STOP a
                                   JOIN ROUTE_STOP b ON b.route_id = a.route_id AND b.stop_order > a.stop_order
                                   WHERE a.route_id = r.route_id
                                     AND NOT EXISTS (
                                       SELECT 1 FROM FARE active_fare
                                       WHERE active_fare.route_id = a.route_id
                                         AND active_fare.from_stop_id = a.stop_id
                                         AND active_fare.to_stop_id = b.stop_id
                                         AND active_fare.effective_from <= CURDATE()
                                         AND (active_fare.effective_to IS NULL OR active_fare.effective_to >= CURDATE())
                                     )) AS missing_pair_count
                           FROM ROUTE r LEFT JOIN ROUTE_STOP rs ON rs.route_id = r.route_id
                           GROUP BY r.route_id
                         ) route_summary
                         ORDER BY route_summary.route_name',
            'stops' => 'SELECT s.*, COUNT(DISTINCT rs.route_id) AS route_count
                        FROM STOP s LEFT JOIN ROUTE_STOP rs ON rs.stop_id = s.stop_id
                        GROUP BY s.stop_id ORDER BY s.stop_name',
            'buses' => 'SELECT b.*, bo.operator_name FROM BUS b
                        JOIN BUS_OPERATOR bo ON bo.operator_id = b.operator_id ORDER BY b.bus_number',
            'fares' => 'SELECT f.*, r.route_name, sf.stop_name AS boarding_stop,
                               st.stop_name AS destination_stop, u.full_name AS admin_name
                        FROM FARE f JOIN ROUTE r ON r.route_id = f.route_id
                        JOIN STOP sf ON sf.stop_id = f.from_stop_id
                        JOIN STOP st ON st.stop_id = f.to_stop_id
                        JOIN `USER` u ON u.user_id = f.managed_by
                        WHERE f.effective_from <= CURDATE()
                          AND (f.effective_to IS NULL OR f.effective_to >= CURDATE())
                          AND EXISTS (SELECT 1 FROM ROUTE_STOP first_stop
                              WHERE first_stop.route_id=f.route_id AND first_stop.stop_id=f.from_stop_id
                                AND first_stop.stop_order=(SELECT MIN(rs.stop_order) FROM ROUTE_STOP rs WHERE rs.route_id=f.route_id))
                          AND EXISTS (SELECT 1 FROM ROUTE_STOP last_stop
                              WHERE last_stop.route_id=f.route_id AND last_stop.stop_id=f.to_stop_id
                                AND last_stop.stop_order=(SELECT MAX(rs.stop_order) FROM ROUTE_STOP rs WHERE rs.route_id=f.route_id))
                        ORDER BY r.route_name',
            'route-stops' => 'SELECT rs.route_id, rs.stop_id, rs.stop_order,
                                     r.route_name, s.stop_name
                              FROM ROUTE_STOP rs JOIN ROUTE r ON r.route_id = rs.route_id
                              JOIN STOP s ON s.stop_id = rs.stop_id
                              ORDER BY r.route_name, rs.stop_order',
        ];

        if ($method === 'GET') {
            json_response(['items' => $pdo->query($queries[$resource])->fetchAll()]);
        }
        require_csrf();

        $specifications = [
            'operators' => ['table' => 'BUS_OPERATOR', 'key' => 'operator_id'],
            'routes' => ['table' => 'ROUTE', 'key' => 'route_id'],
            'stops' => ['table' => 'STOP', 'key' => 'stop_id'],
            'buses' => ['table' => 'BUS', 'key' => 'bus_id'],
            'fares' => ['table' => 'FARE', 'key' => 'fare_id'],
            'route-stops' => ['table' => 'ROUTE_STOP', 'key' => null],
        ];
        $spec = $specifications[$resource];
        if ($method === 'DELETE' && $id !== null) {
            if ($resource === 'route-stops') {
                $stopId = positive_int($_GET['stop_id'] ?? null, 'stop_id');
                $statement = $pdo->prepare('DELETE FROM ROUTE_STOP WHERE route_id = ? AND stop_id = ?');
                $statement->execute([(int)$id, $stopId]);
            } else {
                $statement = $pdo->prepare(
                    "DELETE FROM `{$spec['table']}` WHERE `{$spec['key']}` = ?"
                );
                $statement->execute([(int)$id]);
            }
            if ($statement->rowCount() === 0) {
                json_response(['error' => 'That record was not found.'], 404);
            }
            json_response(['deleted' => true]);
        }

        $data = request_data();

        $fields = match ($resource) {
            'operators' => [
                'operator_name' => required_string($data, 'operator_name', 100),
                'license_no' => required_string($data, 'license_no', 50),
                'contact_phone' => optional_string($data, 'contact_phone', 15),
                'status' => input_text($data['status'] ?? 'Active', 'status'),
            ],
            'routes' => [
                'route_name' => required_string($data, 'route_name', 100),
                'origin' => required_string($data, 'origin', 100),
                'destination' => required_string($data, 'destination', 100),
            ],
            'stops' => [
                'stop_name' => required_string($data, 'stop_name', 100),
                'area' => optional_string($data, 'area', 100),
            ],
            'buses' => [
                'bus_number' => required_string($data, 'bus_number', 20),
                'bus_type' => optional_string($data, 'bus_type', 30),
                'operator_id' => positive_int($data['operator_id'] ?? null, 'operator_id'),
            ],
            'fares' => [
                'route_id' => positive_int($data['route_id'] ?? null, 'route_id'),
                'from_stop_id' => positive_int($data['from_stop_id'] ?? null, 'from_stop_id'),
                'to_stop_id' => positive_int($data['to_stop_id'] ?? null, 'to_stop_id'),
                'approved_fare' => scalar_money($data['approved_fare'] ?? null, 'approved_fare', true),
                'effective_from' => valid_date($data['effective_from'] ?? null, 'effective_from'),
                'effective_to' => valid_date($data['effective_to'] ?? null, 'effective_to', true),
            ],
            'route-stops' => [
                'route_id' => positive_int($data['route_id'] ?? null, 'route_id'),
                'stop_id' => positive_int($data['stop_id'] ?? null, 'stop_id'),
                'stop_order' => positive_int($data['stop_order'] ?? null, 'stop_order'),
            ],
        };

        if ($resource === 'routes'
            && mb_strtolower(trim($fields['origin'])) === mb_strtolower(trim($fields['destination']))) {
            throw new InvalidArgumentException('Origin and destination must be different.');
        }
        if ($resource === 'operators' && !in_array($fields['status'], ['Active', 'Suspended'], true)) {
            throw new InvalidArgumentException('Choose Active or Suspended for operator status.');
        }
        if ($resource === 'fares' && $fields['from_stop_id'] === $fields['to_stop_id']) {
            throw new InvalidArgumentException('Boarding and destination stops must be different.');
        }
        if ($resource === 'fares' && $fields['effective_to'] !== null && $fields['effective_to'] < $fields['effective_from']) {
            throw new InvalidArgumentException('The expiry date cannot be earlier than the start date.');
        }

        if ($resource === 'fares') {
            $fields['managed_by'] = (int)$_SESSION['user']['user_id'];
        }

        // Serialize Admin fare writes by locking the route row in a transaction.
        // The FARE triggers perform the invariant check but intentionally contain
        // no locking reads, because MySQL can reject locks on tables used by the
        // statement that invoked a trigger (including bulk INSERT ... SELECT).
        if ($resource === 'fares' && $method === 'POST' && $id === null) {
            try {
                $pdo->beginTransaction();
                lock_fare_routes($pdo, [$fields['route_id']]);
                assert_fare_period_available(
                    $pdo,
                    $fields['route_id'],
                    $fields['from_stop_id'],
                    $fields['to_stop_id'],
                    $fields['effective_from'],
                    $fields['effective_to']
                );

                $columns = array_keys($fields);
                $placeholders = implode(', ', array_fill(0, count($columns), '?'));
                $quotedColumns = implode(', ', array_map(static fn(string $column): string => chr(96) . $column . chr(96), $columns));
                $statement = $pdo->prepare(
                    "INSERT INTO FARE ({$quotedColumns}) VALUES ({$placeholders})"
                );
                $statement->execute(array_values($fields));
                $newFareId = (int)$pdo->lastInsertId();
                $pdo->commit();
                json_response(['created' => true, 'id' => $newFareId], 201);
            } catch (Throwable $exception) {
                if ($pdo->inTransaction()) {
                    $pdo->rollBack();
                }
                throw $exception;
            }
        }

        if ($resource === 'fares' && $method === 'PUT' && $id !== null) {
            try {
                $pdo->beginTransaction();

                // Read the current route, then lock both route rows in a stable
                // order before locking the FARE row. This gives inserts/updates
                // one route-first lock order and avoids a fare-row/route-row cycle.
                $routeLookup = $pdo->prepare(
                    'SELECT route_id FROM FARE WHERE fare_id = ?'
                );
                $routeLookup->execute([(int)$id]);
                $oldRouteId = $routeLookup->fetchColumn();
                if ($oldRouteId === false) {
                    $pdo->rollBack();
                    json_response(['error' => 'That record was not found.'], 404);
                }

                lock_fare_routes($pdo, [(int)$oldRouteId, $fields['route_id']]);

                // Re-read the target as a current locking read after route locks.
                // If another administrator moved it while we were waiting, abort
                // and ask the caller to refresh rather than locking the wrong route.
                $existingFare = $pdo->prepare(
                    'SELECT route_id FROM FARE WHERE fare_id = ? FOR UPDATE'
                );
                $existingFare->execute([(int)$id]);
                $lockedRouteId = $existingFare->fetchColumn();
                if ($lockedRouteId === false) {
                    $pdo->rollBack();
                    json_response(['error' => 'That record was not found.'], 404);
                }
                if ((int)$lockedRouteId !== (int)$oldRouteId) {
                    throw new InvalidArgumentException(
                        'This fare was changed by another administrator. Refresh the fare list and try again.'
                    );
                }

                assert_fare_period_available(
                    $pdo,
                    $fields['route_id'],
                    $fields['from_stop_id'],
                    $fields['to_stop_id'],
                    $fields['effective_from'],
                    $fields['effective_to'],
                    (int)$id
                );

                $columns = array_keys($fields);
                $assignments = implode(', ', array_map(static fn(string $column): string => chr(96) . $column . chr(96) . ' = ?', $columns));
                $statement = $pdo->prepare(
                    "UPDATE FARE SET {$assignments} WHERE fare_id = ?"
                );
                $statement->execute([...array_values($fields), (int)$id]);
                $pdo->commit();
                json_response(['updated' => true]);
            } catch (Throwable $exception) {
                if ($pdo->inTransaction()) {
                    $pdo->rollBack();
                }
                throw $exception;
            }
        }

        if ($method === 'POST' && $id === null) {
            $columns = array_keys($fields);
            $placeholders = implode(', ', array_fill(0, count($columns), '?'));
            $quotedColumns = implode(', ', array_map(static fn(string $column): string => "`{$column}`", $columns));
            $statement = $pdo->prepare(
                "INSERT INTO `{$spec['table']}` ({$quotedColumns}) VALUES ({$placeholders})"
            );
            $statement->execute(array_values($fields));
            json_response(['created' => true, 'id' => (int)$pdo->lastInsertId()], 201);
        }

        if ($method === 'PUT' && $id !== null) {
            if ($resource === 'route-stops') {
                if ($fields['route_id'] !== (int)$id) {
                    throw new InvalidArgumentException('Route ID cannot be changed here.');
                }
                $statement = $pdo->prepare(
                    'UPDATE ROUTE_STOP SET stop_order = ? WHERE route_id = ? AND stop_id = ?'
                );
                $statement->execute([$fields['stop_order'], $fields['route_id'], $fields['stop_id']]);
            } else {
                $columns = array_keys($fields);
                $assignments = implode(', ', array_map(static fn(string $column): string => "`{$column}` = ?", $columns));
                $statement = $pdo->prepare(
                    "UPDATE `{$spec['table']}` SET {$assignments} WHERE `{$spec['key']}` = ?"
                );
                $statement->execute([...array_values($fields), (int)$id]);
            }
            if ($statement->rowCount() === 0) {
                $exists = $resource === 'route-stops'
                    ? $pdo->prepare('SELECT 1 FROM ROUTE_STOP WHERE route_id = ? AND stop_id = ?')
                    : $pdo->prepare("SELECT 1 FROM `{$spec['table']}` WHERE `{$spec['key']}` = ?");
                $resource === 'route-stops' ? $exists->execute([$fields['route_id'], $fields['stop_id']]) : $exists->execute([(int)$id]);
                if (!$exists->fetchColumn()) {
                    json_response(['error' => 'That record was not found.'], 404);
                }
            }
            json_response(['updated' => true]);
        }

    }

    json_response(['error' => 'Endpoint not found.'], 404);
} catch (InvalidArgumentException $exception) {
    json_response(['error' => $exception->getMessage()], 422);
} catch (PDOException $exception) {
    if ($method === 'POST' && $segments === ['auth', 'register']
        && (int)($exception->errorInfo[1] ?? 0) === 1062) {
        json_response([
            'error' => 'This email is already registered. Please sign in or use a different email address.',
        ], 409);
    }
    error_log('[fare-dispute] Database operation failed: ' . $exception->getMessage());
    $status = in_array((string)$exception->getCode(), ['23000', '45000'], true) ? 409 : 503;
    $message = $status === 409
        ? 'The database rejected this change. Check for duplicate values, related records, or invalid fare details.'
        : 'The database is temporarily unavailable. Check the XAMPP MySQL service and connection settings.';
    json_response(['error' => $message], $status);
} catch (RuntimeException $exception) {
    error_log('[fare-dispute] Server operation failed: ' . $exception->getMessage());
    json_response(['error' => 'The server could not complete this operation. Check the PHP error log.'], 500);
}
