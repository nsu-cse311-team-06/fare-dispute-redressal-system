<?php
declare(strict_types=1);

// Preserve the non-directory /health.php path while sharing the canonical
// handler used by both /health and /health/.
require_once __DIR__ . '/health/index.php';
