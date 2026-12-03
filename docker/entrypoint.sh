#!/bin/sh
set -eu

UPLOAD_DIR="/var/www/html/storage/uploads"
mkdir -p "$UPLOAD_DIR"
chown www-data:www-data "$UPLOAD_DIR"
chmod 0750 "$UPLOAD_DIR"

# Use the app's MySQL service credentials by default. MYSQL_PWD keeps the
# password out of the mysql process argument list.
if [ -n "${DB_HOST:-}" ] && [ -n "${DB_USER:-}" ] && [ -n "${DB_NAME:-}" ]; then
  DB_ADMIN_USER="${DB_ADMIN_USER:-$DB_USER}"
  DB_ADMIN_PASSWORD="${DB_ADMIN_PASSWORD:-${DB_PASSWORD:-}}"

  mysql_admin() {
    MYSQL_PWD="$DB_ADMIN_PASSWORD" mysql --default-character-set=utf8mb4 --protocol=TCP --connect-timeout=5 \
      -h "$DB_HOST" -P "${DB_PORT:-3306}" -u "$DB_ADMIN_USER" "$@"
  }

  import_approved_schema() {
    mysql_admin < /var/www/html/fare_dispute_redressal.sql
  }

  attempt=0
  connection_error=""
  until connection_output="$(mysql_admin -Nse "SELECT 1" 2>&1)"; do
    connection_error="$connection_output"
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 24 ]; then
      echo "ERROR: MySQL connection/authentication failed after 120 seconds for $DB_ADMIN_USER@$DB_HOST:${DB_PORT:-3306}. Last error: $connection_error. No schema SQL was executed." >&2
      exit 1
    fi
    echo "Waiting for MySQL connection/authentication ($attempt/24). Last error: $connection_error"
    sleep 5
  done
  echo "MySQL connection authenticated as $DB_ADMIN_USER@$DB_HOST:${DB_PORT:-3306}."

  db_exists="$(mysql_admin -Nse "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name = '$DB_NAME'")"
  if [ "$db_exists" = "0" ]; then
    echo "Database $DB_NAME is absent; performing the one-time initial import."
    import_approved_schema
    echo "Initial FareCare schema import completed."
  else
    actual_tables="$(mysql_admin -Nse "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = '$DB_NAME' AND table_type = 'BASE TABLE'")"
    expected_tables="$(mysql_admin -Nse "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = '$DB_NAME' AND table_type = 'BASE TABLE' AND table_name IN ('USER','BUS_OPERATOR','BUS','ROUTE','STOP','ROUTE_STOP','FARE','COMPLAINT','COMPLAINT_PHOTO','COMPLAINT_REVIEW')")"
    actual_views="$(mysql_admin -Nse "SELECT COUNT(*) FROM information_schema.views WHERE table_schema = '$DB_NAME'")"
    expected_views="$(mysql_admin -Nse "SELECT COUNT(*) FROM information_schema.views WHERE table_schema = '$DB_NAME' AND table_name IN ('v_complaint_details','v_operator_complaints','v_route_disputes','v_current_fares')")"
    actual_triggers="$(mysql_admin -Nse "SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema = '$DB_NAME'")"
    expected_triggers="$(mysql_admin -Nse "SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema = '$DB_NAME' AND trigger_name IN ('trg_fare_bi','trg_fare_bu','trg_complaint_bi','trg_complaint_bu','trg_review_bi','trg_review_bu','trg_review_ai')")"
    expected_indexes="$(mysql_admin -Nse "SELECT COUNT(DISTINCT index_name) FROM information_schema.statistics WHERE table_schema = '$DB_NAME' AND index_name IN ('idx_complaint_status','idx_complaint_passenger','idx_complaint_bus','idx_complaint_fare','idx_fare_lookup','idx_review_complaint')")"

    if [ "$actual_tables" = "10" ] && [ "$expected_tables" = "10" ] \
      && [ "$actual_views" = "4" ] && [ "$expected_views" = "4" ] \
      && [ "$actual_triggers" = "7" ] && [ "$expected_triggers" = "7" ] \
      && [ "$expected_indexes" = "6" ]; then
      echo "Complete approved FareCare schema detected (10 tables, 4 views, 6 named indexes, 7 triggers). Preserving schema and existing user records."
    elif [ "$actual_tables" = "0" ] && [ "$actual_views" = "0" ] && [ "$actual_triggers" = "0" ]; then
      echo "Database $DB_NAME exists but contains no schema objects; performing the one-time initial import."
      import_approved_schema
      echo "Initial FareCare schema import completed."
    else
      echo "ERROR: Database $DB_NAME has an unexpected/partial schema. Tables $actual_tables/$expected_tables, views $actual_views/$expected_views, triggers $actual_triggers/$expected_triggers, named indexes $expected_indexes/6. Refusing to execute destructive SQL." >&2
      exit 1
    fi
  fi

  data_migration_ran=0
  mysql_admin "$DB_NAME" < /var/www/html/docker/nullable-identifiers.sql
  mysql_admin "$DB_NAME" < /var/www/html/docker/repair-current-fares.sql
  echo "Current route fares remain active beyond today."
  echo "Unpublished operator licence and vehicle registration placeholders cleared."
  mysql_admin "$DB_NAME" < /var/www/html/docker/cleanup-duplicate-curated-routes.sql
  mysql_admin "$DB_NAME" < /var/www/html/docker/repair-curated-route-names.sql
  broken_curated_labels=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE WHERE LOCATE(BINARY '?',BINARY route_name)>0 OR LOCATE(BINARY CHAR(26),BINARY route_name)>0 OR LOCATE(BINARY CONVERT(0xEFBFBD USING utf8mb4),BINARY route_name)>0")
  if [ "$broken_curated_labels" != "0" ]; then
    echo "ERROR: $broken_curated_labels curated route labels still contain encoding damage after repair." >&2
    exit 1
  fi
  echo "Curated route labels normalized; existing route IDs, fares and complaints preserved."

  # Avoid re-importing the full course dataset on every restart. Reconcile it only
  # when the fixed route catalogue or the required course records are incomplete.
  catalogue_ready=$(mysql_admin "$DB_NAME" -Nse "SELECT IF((SELECT COUNT(*) FROM ROUTE)>=150 AND (SELECT COUNT(*) FROM STOP)>=358 AND (SELECT COUNT(*) FROM ROUTE_STOP)>=2672 AND (SELECT COUNT(*) FROM BUS_OPERATOR)>0 AND (SELECT COUNT(*) FROM BUS)>0 AND (SELECT COUNT(*) FROM \`USER\`)>0 AND (SELECT COUNT(*) FROM COMPLAINT)>0 AND (SELECT COUNT(*) FROM COMPLAINT_PHOTO)>0 AND (SELECT COUNT(*) FROM COMPLAINT_REVIEW)>0,1,0)")
  if [ "$catalogue_ready" != "1" ]; then
    data_migration_ran=1
    echo "Reconciling the route catalogue and course records."
    mysql_admin "$DB_NAME" < /var/www/html/docker/course-population.sql
    mysql_admin "$DB_NAME" < /var/www/html/docker/cleanup-duplicate-curated-routes.sql
    mysql_admin "$DB_NAME" < /var/www/html/docker/curated-dhaka-routes.sql
    mysql_admin "$DB_NAME" < /var/www/html/docker/complete-route-catalogue.sql
    mysql_admin "$DB_NAME" < /var/www/html/docker/cleanup-duplicate-curated-routes.sql
    echo "Route catalogue and ten-table course data reconciled."
  else
    echo "Complete route catalogue and course data already present; skipping full data import."
  fi

  # Restore the generated course-evidence assets into the persistent upload volume
  # without overwriting files uploaded by passengers.
  if [ -d /var/www/html/assets/course-evidence ]; then
    find /var/www/html/assets/course-evidence -maxdepth 1 -type f -name 'course-evidence-*.jpg' -exec cp -n {} "$UPLOAD_DIR/" \;
    chown www-data:www-data "$UPLOAD_DIR"/course-evidence-*.jpg 2>/dev/null || true
  fi

  route_count=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE")
  route_stop_count=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE_STOP")
  expected_pairs=$(mysql_admin "$DB_NAME" -Nse "SELECT CAST(COALESCE(SUM(pair_count),0) AS UNSIGNED) FROM (SELECT COUNT(*)*(COUNT(*)-1)/2 AS pair_count FROM ROUTE_STOP GROUP BY route_id) route_pairs")
  active_fares=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM (SELECT DISTINCT route_id,from_stop_id,to_stop_id FROM FARE WHERE effective_from<=CURDATE() AND (effective_to IS NULL OR effective_to>=CURDATE())) active_route_pairs")
  missing_routes=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE r WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=r.route_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE()))")
  missing_pairs=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE_STOP a JOIN ROUTE_STOP b ON b.route_id=a.route_id AND b.stop_order>a.stop_order WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=a.route_id AND f.from_stop_id=a.stop_id AND f.to_stop_id=b.stop_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE()))")
  invalid_fares=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM FARE WHERE effective_from<=CURDATE() AND (effective_to IS NULL OR effective_to>=CURDATE()) AND (approved_fare IS NULL OR approved_fare<=0 OR distance_km IS NULL OR distance_km<=0)")
  if [ "$active_fares" != "$expected_pairs" ] || [ "$missing_routes" != "0" ] || [ "$missing_pairs" != "0" ] || [ "$invalid_fares" != "0" ]; then
    data_migration_ran=1
    echo "Rebuilding the route-distance fare schedule."
    mysql_admin "$DB_NAME" < /var/www/html/docker/map-calculated-fares.sql
    mysql_admin "$DB_NAME" < /var/www/html/docker/fill-remaining-route-fares.sql
    active_fares=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM (SELECT DISTINCT route_id,from_stop_id,to_stop_id FROM FARE WHERE effective_from<=CURDATE() AND (effective_to IS NULL OR effective_to>=CURDATE())) active_route_pairs")
    missing_routes=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE r WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=r.route_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE()))")
    missing_pairs=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM ROUTE_STOP a JOIN ROUTE_STOP b ON b.route_id=a.route_id AND b.stop_order>a.stop_order WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=a.route_id AND f.from_stop_id=a.stop_id AND f.to_stop_id=b.stop_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE()))")
    invalid_fares=$(mysql_admin "$DB_NAME" -Nse "SELECT COUNT(*) FROM FARE WHERE effective_from<=CURDATE() AND (effective_to IS NULL OR effective_to>=CURDATE()) AND (approved_fare IS NULL OR approved_fare<=0 OR distance_km IS NULL OR distance_km<=0)")
  else
    echo "Complete route-distance fare schedule already present; skipping fare rebuild."
  fi
  if [ "$route_count" -lt "150" ] || [ "$route_stop_count" -lt "2672" ] || [ "$active_fares" != "$expected_pairs" ] || [ "$missing_routes" != "0" ] || [ "$missing_pairs" != "0" ] || [ "$invalid_fares" != "0" ]; then
    echo "ERROR: fare coverage failed (routes=$route_count (minimum 150), route_stops=$route_stop_count (minimum 2672), active_fares=$active_fares, expected_pairs=$expected_pairs, missing_routes=$missing_routes, missing_pairs=$missing_pairs, invalid_fares=$invalid_fares)."
    exit 1
  fi
  echo "Verified: $route_count routes, $route_stop_count route-stop links, $active_fares covered downstream pairs, and $invalid_fares invalid fare rows."
  if [ "$data_migration_ran" = "1" ]; then
    mysql_admin "$DB_NAME" < /var/www/html/scripts/test-crud-all-tables.sql
    echo "Transactional CRUD integration tests passed for all ten tables."
  else
    echo "All ten tables and the full fare schedule are already complete; skipping repeat CRUD tests on restart."
  fi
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
