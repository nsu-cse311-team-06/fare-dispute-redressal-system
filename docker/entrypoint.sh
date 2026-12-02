#!/bin/sh
set -eu

UPLOAD_DIR="/var/www/html/storage/uploads"
mkdir -p "$UPLOAD_DIR"
chown www-data:www-data "$UPLOAD_DIR"
chmod 0750 "$UPLOAD_DIR"

# Safe first-install bootstrap. The approved SQL begins with DROP DATABASE,
# so it is only ever executed when the target DB is absent or has zero tables.
# Existing complete schemas are preserved; partial schemas fail closed.
if [ -n "${DB_HOST:-}" ] && [ -n "${DB_USER:-}" ] && [ -n "${DB_NAME:-}" ]; then
  DB_ADMIN_USER="${DB_ADMIN_USER:-$DB_USER}"
  DB_ADMIN_PASSWORD="${DB_ADMIN_PASSWORD:-${DB_PASSWORD:-}}"
  attempt=0

  until mysql --protocol=TCP --connect-timeout=5 -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_ADMIN_USER" --password="$DB_ADMIN_PASSWORD" -Nse "SELECT 1" >/dev/null 2>&1; do
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 24 ]; then
      echo "ERROR: MySQL readiness/authentication failed after 120 seconds. Check Railway DB_HOST/PORT and DB_ADMIN credentials; no schema SQL was executed." >&2
      exit 1
    fi
    echo "Waiting for MySQL/admin authentication ($attempt/24)..."
    sleep 5
  done

  db_exists="$(mysql --protocol=TCP -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_ADMIN_USER" --password="$DB_ADMIN_PASSWORD" -Nse "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name = '${DB_NAME}'")"
  if [ "$db_exists" = "0" ]; then
    echo "Database $DB_NAME is absent; performing the one-time initial import."
    mysql --protocol=TCP -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_ADMIN_USER" --password="$DB_ADMIN_PASSWORD" < /var/www/html/fare_dispute_redressal.sql
    echo "Initial FareCare schema import completed."
  else
    actual_tables="$(mysql --protocol=TCP -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_ADMIN_USER" --password="$DB_ADMIN_PASSWORD" -Nse "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = '${DB_NAME}' AND table_type = 'BASE TABLE'")"
    expected_tables="$(mysql --protocol=TCP -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_ADMIN_USER" --password="$DB_ADMIN_PASSWORD" -Nse "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = '${DB_NAME}' AND table_type = 'BASE TABLE' AND table_name IN ('USER','BUS_OPERATOR','BUS','ROUTE','STOP','ROUTE_STOP','FARE','COMPLAINT','COMPLAINT_PHOTO','COMPLAINT_REVIEW')")"
    if [ "$actual_tables" = "10" ] && [ "$expected_tables" = "10" ]; then
      echo "Existing approved 10-table FareCare schema detected. Preserving data; no import or migration executed."
    elif [ "$actual_tables" = "0" ]; then
      echo "Database $DB_NAME exists but is empty; performing the one-time initial import."
      mysql --protocol=TCP -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_ADMIN_USER" --password="$DB_ADMIN_PASSWORD" < /var/www/html/fare_dispute_redressal.sql
      echo "Initial FareCare schema import completed."
    else
      echo "ERROR: Database $DB_NAME has an unexpected/partial schema ($actual_tables base tables; $expected_tables expected tables matched). Refusing to execute destructive SQL." >&2
      exit 1
    fi
  fi
fi

exec "$@"
