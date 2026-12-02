#!/bin/sh
set -eu

UPLOAD_DIR="/var/www/html/storage/uploads"
mkdir -p "$UPLOAD_DIR"
chown www-data:www-data "$UPLOAD_DIR"
chmod 0750 "$UPLOAD_DIR"

exec "$@"
