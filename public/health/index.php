<?php
declare(strict_types=1);

// Liveness only: confirm Apache/PHP can serve requests independently of MySQL.
// Database connectivity, schema, and data readiness are checked by the
// container entrypoint before Apache starts.
http_response_code(200);
header('Content-Type: text/plain; charset=utf-8');
header('Cache-Control: no-store');
echo "ok\n";
