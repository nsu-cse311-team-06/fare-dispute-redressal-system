#!/bin/sh
set -eu

UPLOAD_DIR="/var/www/html/storage/uploads"
mkdir -p "$UPLOAD_DIR"
chown www-data:www-data "$UPLOAD_DIR"
chmod 0750 "$UPLOAD_DIR"

# Wait for Railway's private MySQL service before booting Apache.
if [ -n "${DB_HOST:-}" ] && [ -n "${DB_USER:-}" ] && [ -n "${DB_NAME:-}" ]; then
  attempt=0
  until mysql --connect-timeout=5 -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_USER" -p"$DB_PASSWORD" -Nse "SELECT 1" >/dev/null 2>&1; do
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 60 ]; then
      echo "MySQL did not become available after 5 minutes." >&2
      exit 1
    fi
    echo "Waiting for MySQL ($attempt/60)..."
    sleep 5
  done

  # A separate metadata schema records the one-time import. If an import fails
  # before its marker is written, the next boot safely retries from a clean DB.
  # The project schema is never re-imported after the marker has been committed.
  schema_installed="$(mysql -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_USER" -p"$DB_PASSWORD" -Nse "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'fareline_internal' AND table_name = 'schema_installations' AND table_type = 'BASE TABLE'" 2>/dev/null || true)"
  migration_complete="0"
  if [ "$schema_installed" = "1" ]; then
    migration_complete="$(mysql -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_USER" -p"$DB_PASSWORD" -Nse "SELECT COUNT(*) FROM fareline_internal.schema_installations WHERE schema_version = 1" 2>/dev/null || true)"
  fi

  if [ "$migration_complete" != "1" ]; then
    echo "Installing initial Fareline database schema..."
    mysql -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_USER" -p"$DB_PASSWORD" < /var/www/html/fare_dispute_redressal.sql
    mysql -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_USER" -p"$DB_PASSWORD" -e "CREATE DATABASE IF NOT EXISTS fareline_internal; CREATE TABLE IF NOT EXISTS fareline_internal.schema_installations (schema_version INT PRIMARY KEY, installed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP); INSERT IGNORE INTO fareline_internal.schema_installations (schema_version) VALUES (1)"
    echo "Initial Fareline database schema installed."
  else
    echo "Fareline schema version 1 is already installed; preserving existing data."
  fi
fi

exec "$@"
