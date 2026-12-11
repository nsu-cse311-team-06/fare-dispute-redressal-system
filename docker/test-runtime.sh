#!/bin/sh
set -eu

BASE_URL="${1:-http://127.0.0.1:8080}"
CONTAINER="${2:-fareline-runtime-test}"

check_health() {
    path="$1"
    body="$(curl --silent --show-error --fail "$BASE_URL$path")"
    if [ "$body" != "ok" ]; then
        echo "Health route $path returned an unexpected body: $body" >&2
        exit 1
    fi
}

check_health "/health"
check_health "/health/"

docker exec "$CONTAINER" sh -ec '
    upload_dir="/var/www/html/storage/uploads"
    test -d "$upload_dir"
    test "$(stat -c "%U:%G" "$upload_dir")" = "www-data:www-data"
    test "$(stat -c "%a" "$upload_dir")" = "750"

    # The runtime image must contain only the files required to serve Fareline.
    test -f /var/www/html/fare_dispute_redressal.sql
    test -d /var/www/html/public
    test -d /var/www/html/src
    for path in /var/www/html/private /var/www/html/docs /var/www/html/data /var/www/html/pages-preview /var/www/html/scripts /var/www/html/README.md; do
        if [ -e "$path" ]; then
            echo "Development-only or private path leaked into the runtime image: $path" >&2
            exit 1
        fi
    done
'

docker exec "$CONTAINER" su -s /bin/sh www-data -c 'printf "runtime-check\\n" > /var/www/html/storage/uploads/.runtime-write-check && test -s /var/www/html/storage/uploads/.runtime-write-check && rm -f /var/www/html/storage/uploads/.runtime-write-check'

echo "PASS: /health, /health/, and www-data persistent-upload access."
