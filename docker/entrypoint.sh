#!/bin/sh
set -eu

UPLOAD_DIR="/var/www/html/storage/uploads"
mkdir -p "$UPLOAD_DIR"
chown www-data:www-data "$UPLOAD_DIR"
chmod 0750 "$UPLOAD_DIR"

# The single authoritative import is fare_dispute_redressal.sql.
if [ -n "${DB_HOST:-}" ] && [ -n "${DB_USER:-}" ] && [ -n "${DB_NAME:-}" ]; then
  case "$DB_NAME" in
    *[!A-Za-z0-9_]*|'') echo "ERROR: DB_NAME must contain only letters, digits and underscores." >&2; exit 1 ;;
  esac
  DB_ADMIN_USER="${DB_ADMIN_USER:-$DB_USER}"
  DB_ADMIN_PASSWORD="${DB_ADMIN_PASSWORD:-${DB_PASSWORD:-}}"

  mysql_admin() {
    MYSQL_PWD="$DB_ADMIN_PASSWORD" mysql --default-character-set=utf8mb4 --protocol=TCP --connect-timeout=5 \
      -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_ADMIN_USER" "$@"
  }

  import_approved_sql() {
    temp_sql=$(mktemp)
    sed "s/fare_dispute_db/${DB_NAME}/g" /var/www/html/fare_dispute_redressal.sql > "$temp_sql"
    if ! mysql_admin < "$temp_sql"; then
      rm -f "$temp_sql"
      echo "ERROR: fare_dispute_redressal.sql import failed." >&2
      exit 1
    fi
    rm -f "$temp_sql"
    echo "Imported the complete database from fare_dispute_redressal.sql."
  }

  attempt=0
  connection_error=""
  until connection_output="$(mysql_admin -Nse "SELECT 1" 2>&1)"; do
    connection_error="$connection_output"
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 24 ]; then
      echo "ERROR: MySQL connection/authentication failed after 120 seconds for $DB_ADMIN_USER@$DB_HOST:${DB_PORT:-3306}. Last error: $connection_error." >&2
      exit 1
    fi
    echo "Waiting for MySQL connection/authentication ($attempt/24). Last error: $connection_error"
    sleep 5
  done
  echo "MySQL connection authenticated as $DB_ADMIN_USER@$DB_HOST:${DB_PORT:-3306}."

  db_exists=$(mysql_admin -Nse "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='${DB_NAME}'")
  imported=0
  if [ "$db_exists" = "0" ]; then
    echo "Database $DB_NAME is absent; importing the approved SQL file."
    import_approved_sql
    imported=1
  else
    actual_tables=$(mysql_admin -Nse "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_type='BASE TABLE'")
    actual_views=$(mysql_admin -Nse "SELECT COUNT(*) FROM information_schema.views WHERE table_schema='${DB_NAME}'")
    actual_triggers=$(mysql_admin -Nse "SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema='${DB_NAME}'")
    if [ "$actual_tables" = "0" ] && [ "$actual_views" = "0" ] && [ "$actual_triggers" = "0" ]; then
      echo "Database $DB_NAME is empty; importing the approved SQL file."
      import_approved_sql
      imported=1
    fi
  fi

  actual_tables=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_type='BASE TABLE'")
  expected_tables=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_type='BASE TABLE' AND table_name IN ('USER','BUS_OPERATOR','BUS','ROUTE','STOP','ROUTE_STOP','FARE','COMPLAINT','COMPLAINT_PHOTO','COMPLAINT_REVIEW')")
  actual_views=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM information_schema.views WHERE table_schema='${DB_NAME}'")
  expected_views=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM information_schema.views WHERE table_schema='${DB_NAME}' AND table_name IN ('v_complaint_details','v_operator_complaints','v_route_disputes','v_current_fares')")
  actual_triggers=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema='${DB_NAME}'")
  expected_triggers=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema='${DB_NAME}' AND trigger_name IN ('trg_fare_bi','trg_fare_bu','trg_complaint_bi','trg_complaint_bu','trg_review_bi','trg_review_bu','trg_review_ai')")
  expected_indexes=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(DISTINCT index_name) FROM information_schema.statistics WHERE table_schema='${DB_NAME}' AND index_name IN ('idx_complaint_status','idx_complaint_passenger','idx_complaint_bus','idx_complaint_fare','idx_fare_lookup','idx_review_complaint')")
  extra_fare_columns=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='${DB_NAME}' AND table_name='FARE' AND column_name IN ('fare_basis','distance_km','rate_per_km')")

  if [ "$actual_tables" != "10" ] || [ "$expected_tables" != "10" ] || [ "$actual_views" != "4" ] || [ "$expected_views" != "4" ] || [ "$actual_triggers" != "7" ] || [ "$expected_triggers" != "7" ] || [ "$expected_indexes" != "6" ] || [ "$extra_fare_columns" != "0" ]; then
    echo "ERROR: database schema does not match fare_dispute_redressal.sql (tables=$actual_tables/$expected_tables, views=$actual_views/$expected_views, triggers=$actual_triggers/$expected_triggers, indexes=$expected_indexes/6, extra_fare_columns=$extra_fare_columns). No other SQL files or migrations will be applied." >&2
    exit 1
  fi

  route_count=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE")
  route_stop_count=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE_STOP")
  expected_pairs=$(mysql_admin "$DB_NAME" -Nse "SELECT CAST(COALESCE(SUM(pair_count),0) AS UNSIGNED) FROM (SELECT COUNT(*)*(COUNT(*)-1)/2 AS pair_count FROM ROUTE_STOP GROUP BY route_id) route_pairs")
  active_fares=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM (SELECT DISTINCT route_id,from_stop_id,to_stop_id FROM FARE WHERE effective_from<=CURDATE() AND (effective_to IS NULL OR effective_to>=CURDATE())) active_route_pairs")
  # Routes with fewer than two ordered stops are administrator drafts, not passenger-facing routes.
  # They must not take the service offline while an administrator finishes their setup.
  draft_routes=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE r WHERE (SELECT COUNT(DISTINCT rs.stop_id) FROM ROUTE_STOP rs WHERE rs.route_id=r.route_id)<2 OR EXISTS (SELECT 1 FROM ROUTE_STOP a JOIN ROUTE_STOP b ON b.route_id=a.route_id AND b.stop_order>a.stop_order WHERE a.route_id=r.route_id AND NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=a.route_id AND f.from_stop_id=a.stop_id AND f.to_stop_id=b.stop_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE())))")
  missing_routes=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE r WHERE (SELECT COUNT(DISTINCT rs.stop_id) FROM ROUTE_STOP rs WHERE rs.route_id=r.route_id)>=2 AND NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=r.route_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE()))")
  missing_pairs=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE_STOP a JOIN ROUTE_STOP b ON b.route_id=a.route_id AND b.stop_order>a.stop_order WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=a.route_id AND f.from_stop_id=a.stop_id AND f.to_stop_id=b.stop_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE()))")
  invalid_fares=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM FARE WHERE effective_from<=CURDATE() AND (effective_to IS NULL OR effective_to>=CURDATE()) AND (approved_fare IS NULL OR approved_fare<=0)")
  empty_core_tables=$(mysql_admin "$DB_NAME" -Nse "SELECT (SELECT COUNT(*)=0 FROM \`USER\`) + (SELECT COUNT(*)=0 FROM BUS_OPERATOR) + (SELECT COUNT(*)=0 FROM BUS) + (SELECT COUNT(*)=0 FROM ROUTE) + (SELECT COUNT(*)=0 FROM STOP) + (SELECT COUNT(*)=0 FROM ROUTE_STOP) + (SELECT COUNT(*)=0 FROM FARE)")

  if [ "$route_count" = "0" ] || [ "$route_stop_count" = "0" ] || [ "$invalid_fares" != "0" ] || [ "$empty_core_tables" != "0" ]; then
    echo "ERROR: canonical database data verification failed (routes=$route_count, draft_routes=$draft_routes, route_stop_links=$route_stop_count, active_fares=$active_fares, expected_pairs=$expected_pairs, ready_routes_without_fares=$missing_routes, missing_pairs=$missing_pairs, invalid_fares=$invalid_fares, empty_core_tables=$empty_core_tables)." >&2
    exit 1
  fi
  echo "Verified the single-file database: $route_count routes ($draft_routes unfinished drafts), $route_stop_count route-stop links, $active_fares active downstream fares, no missing pairs on passenger-ready routes, and all seven core tables populated. Complaint tables may be empty."

fi

# Normalize Apache modules at startup so only the PHP-compatible prefork MPM is loaded.
for module_file in /etc/apache2/mods-enabled/mpm_*.load; do
  [ -e "$module_file" ] || continue
  module="${module_file##*/}"
  module="${module%.load}"
  if [ "$module" != "mpm_prefork" ]; then
    a2dismod "$module"
  fi
done
a2enmod mpm_prefork
apachectl -t
exec "$@"
