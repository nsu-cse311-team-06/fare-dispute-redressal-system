<?php
declare(strict_types=1);

// Liveness only: Railway must be able to verify Apache/PHP independently of
// transient database connectivity. Database readiness is checked at startup.
http_response_code(200);
header('Content-Type: text/plain; charset=utf-8');
header('Cache-Control: no-store');
echo "ok\n";
