# Railway Runtime and Storage Validation

Last verified: 11 December 2026.

## Deployed service contract

The production Fareline service uses the repository's root Dockerfile and the main branch. Railway's health-check path is `/health/` with a 180-second timeout. The production evidence volume is mounted at:

**`/var/www/html/storage/uploads`**

That path is outside Apache's public document root. The evidence directory is persistent application data, not a separate Railway service.

## Health-check semantics

Both `/health` and `/health/` return HTTP 200 with the plain-text body `ok` when Apache/PHP is serving requests. This is a **liveness** check; it intentionally does not make a database query. It must remain fast and independent of transient database connection delays.

Database readiness is a separate startup responsibility in `docker/entrypoint.sh`. When the Railway `DB_*` connection settings are present, the entrypoint:

1. Authenticates to MySQL and retries connection attempts for up to 120 seconds.
2. Imports the canonical SQL only when the configured database is absent or empty.
3. Verifies the ten expected tables, four views, seven triggers, six named indexes, and the absence of non-ERD FARE columns.
4. Checks that every route has active fares for all downstream stop pairs and that the ten tables are populated.
5. Stops startup when schema or data validation fails rather than applying secondary SQL files.

The health endpoint must not be used to bypass these startup checks.

## Persistent upload-volume contract

At startup, `docker/entrypoint.sh` creates the upload directory if needed, assigns it to `www-data:www-data`, and applies mode `0750`. The web process must be able to write complaint evidence there; unrelated users must not receive broader access.

Git ignores uploaded evidence files. Only the directory placeholder and access-control file belong in source control. Never commit real passenger evidence or use a test run to overwrite the production volume.

## Automated verification

The Fareline runtime validation GitHub Actions workflow builds the production Dockerfile with no database credentials, starts the container with a fresh named volume, checks both health paths, verifies upload-directory ownership and permissions, proves that `www-data` can create and remove a test file, and runs PHP syntax checks.

To run the same runtime check locally, use this disposable test volume:

```sh
docker build --tag fareline-runtime .
docker volume create fareline-runtime-test
docker run --detach --name fareline-runtime-test --publish 8080:80 --mount type=volume,source=fareline-runtime-test,target=/var/www/html/storage/uploads fareline-runtime
sh docker/test-runtime.sh http://127.0.0.1:8080 fareline-runtime-test
docker exec fareline-runtime-test sh -ec 'find public src scripts -type f -name "*.php" -print0 | xargs -0 -n1 php -l'
docker rm --force fareline-runtime-test
docker volume rm fareline-runtime-test
```

Do not point these commands at the production volume.

## Why storage does not have an individual Railway deployment check

Railway deploys the Fareline application container, not the `storage/` directory as a service. The upload directory is attached as a persistent volume at runtime. Its ownership, permissions, and write access are therefore tested from inside the built application container by the runtime workflow. A separate deployment status for `storage/` would be misleading.
