<?php
declare(strict_types=1);

require_once __DIR__ . '/../../src/bootstrap.php';

try {
    database()->query('SELECT 1');
    http_response_code(200);
    header('Content-Type: text/plain; charset=utf-8');
    header('Cache-Control: no-store');
    echo "ok\n";
} catch (Throwable $exception) {
    error_log('[fare-dispute] Health check failed: ' . $exception->getMessage());
    http_response_code(503);
    header('Content-Type: text/plain; charset=utf-8');
    header('Cache-Control: no-store');
    echo "temporarily unavailable\n";
}
