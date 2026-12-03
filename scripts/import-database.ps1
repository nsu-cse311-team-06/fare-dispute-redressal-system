[CmdletBinding()]
param(
    [string]$DatabaseName = 'fare_dispute_db',
    [string]$HostName = $(if ($env:DB_HOST) { $env:DB_HOST } else { '127.0.0.1' }),
    [int]$Port = $(if ($env:DB_PORT) { [int]$env:DB_PORT } else { 3306 }),
    [string]$User = $(if ($env:DB_USER) { $env:DB_USER } else { 'root' }),
    [string]$Password = $env:DB_PASSWORD,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if ($DatabaseName -notmatch '^[A-Za-z0-9_]+$') {
    throw 'DatabaseName may contain only letters, digits, and underscores.'
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$sqlPath = Join-Path $repoRoot 'fare_dispute_redressal.sql'
if (-not (Test-Path -LiteralPath $sqlPath)) {
    throw "Approved SQL file not found: $sqlPath"
}

$mysql = 'C:\xampp\mysql\bin\mysql.exe'
if (-not (Test-Path -LiteralPath $mysql)) {
    $mysqlCommand = Get-Command mysql -ErrorAction SilentlyContinue
    if ($mysqlCommand) { $mysql = $mysqlCommand.Source }
    else { throw 'mysql.exe was not found. Install/start XAMPP MySQL or add mysql.exe to PATH.' }
}

$previousMysqlPassword = $env:MYSQL_PWD
$tempSql = Join-Path ([IO.Path]::GetTempPath()) ("fareline-import-" + [guid]::NewGuid().ToString('N') + '.sql')

try {
    $env:MYSQL_PWD = [string]$Password
    $connectionArgs = @('--default-character-set=utf8mb4', '--protocol=TCP', '-h', $HostName, '-P', [string]$Port, '-u', $User)

    $exists = & $mysql @connectionArgs -Nse "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name = '$DatabaseName'"
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not connect to MySQL. Check host, port, username, and password.'
    }
    if ([int]$exists -gt 0 -and -not $Force) {
        throw "Database '$DatabaseName' already exists. Nothing was changed. Back it up first, then rerun with -Force only if you intentionally want to DROP and recreate it."
    }

    $sql = [IO.File]::ReadAllText($sqlPath)
    $sql = $sql.Replace('fare_dispute_db', $DatabaseName)

    [IO.File]::WriteAllText($tempSql, $sql, (New-Object Text.UTF8Encoding($false)))

    Write-Host "Importing approved schema into '$DatabaseName' using SQL..."
    $schemaCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' < "' + $tempSql + '"'
    & $env:ComSpec /d /s /c $schemaCommand
    if ($LASTEXITCODE -ne 0) {
        throw 'SQL import failed. The database may contain a partial import; inspect it before retrying.'
    }

    $identifierMigration = Join-Path $repoRoot 'docker\\nullable-identifiers.sql'
    if (-not (Test-Path -LiteralPath $identifierMigration)) { throw "Identifier migration not found: $identifierMigration" }
    Write-Host 'Clearing unpublished placeholder licence and registration numbers...'
    $identifierCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $identifierMigration + '"'
    & $env:ComSpec /d /s /c $identifierCommand
    if ($LASTEXITCODE -ne 0) { throw 'Nullable identifier migration failed.' }
    $curatedNameRepair = Join-Path $repoRoot 'docker\repair-curated-route-names.sql'
    if (-not (Test-Path -LiteralPath $curatedNameRepair)) { throw "Curated route-name repair not found: $curatedNameRepair" }
    $curatedNameRepairCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $curatedNameRepair + '"'
    & $env:ComSpec /d /s /c $curatedNameRepairCommand
    if ($LASTEXITCODE -ne 0) { throw 'Curated route-name repair failed.' }

    $fareRepairPath = Join-Path $repoRoot 'docker\repair-current-fares.sql'
    if (-not (Test-Path -LiteralPath $fareRepairPath)) { throw "Current fare repair migration not found: $fareRepairPath" }
    $fareRepairCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $fareRepairPath + '"'
    & $env:ComSpec /d /s /c $fareRepairCommand
    if ($LASTEXITCODE -ne 0) { throw 'Current fare repair migration failed.' }

    $cleanupPath = Join-Path $repoRoot 'docker\cleanup-duplicate-curated-routes.sql'
    if (-not (Test-Path -LiteralPath $cleanupPath)) { throw "Route cleanup migration not found: $cleanupPath" }
    Write-Host 'Removing duplicate unpriced curated routes and the retired starter route...'
    $cleanupCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $cleanupPath + '"'
    & $env:ComSpec /d /s /c $cleanupCommand
    if ($LASTEXITCODE -ne 0) { throw 'Duplicate route cleanup failed.' }

    $coursePath = Join-Path $repoRoot 'docker\\course-population.sql'
    if (-not (Test-Path -LiteralPath $coursePath)) {
        throw "Complete course population SQL not found: $coursePath"
    }
    Write-Host 'Populating all ten tables with source-linked transport records and connected course cases...'
    $courseCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $coursePath + '"'
    & $env:ComSpec /d /s /c $courseCommand
    if ($LASTEXITCODE -ne 0) {
        throw 'Complete course population SQL failed. Inspect the database before retrying.'
    }
    & $env:ComSpec /d /s /c $cleanupCommand
    if ($LASTEXITCODE -ne 0) { throw 'Post-population route cleanup failed.' }

    $curatedRoutePath = Join-Path $repoRoot 'docker\curated-dhaka-routes.sql'
    if (-not (Test-Path -LiteralPath $curatedRoutePath)) { throw "Curated route SQL not found: $curatedRoutePath" }
    Write-Host 'Importing the 50 curated route variants with readable service labels...'
    $curatedRouteCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $curatedRoutePath + '"'
    & $env:ComSpec /d /s /c $curatedRouteCommand
    if ($LASTEXITCODE -ne 0) { throw 'Curated route population failed.' }

    $routeCataloguePath = Join-Path $repoRoot 'docker\complete-route-catalogue.sql'
    if (-not (Test-Path -LiteralPath $routeCataloguePath)) { throw "Complete route catalogue SQL not found: $routeCataloguePath" }
    Write-Host 'Applying all 99 mapped routes, 359 shared stop labels, and their ordered stop links...'
    $routeCatalogueCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $routeCataloguePath + '"'
    & $env:ComSpec /d /s /c $routeCatalogueCommand
    if ($LASTEXITCODE -ne 0) { throw 'Complete route catalogue import failed.' }
    & $env:ComSpec /d /s /c $cleanupCommand
    if ($LASTEXITCODE -ne 0) { throw 'Post-catalogue cleanup failed.' }

    $mapFarePath = Join-Path $repoRoot 'docker\map-calculated-fares.sql'
    if (-not (Test-Path -LiteralPath $mapFarePath)) {
        throw "Route-distance fare SQL not found: $mapFarePath"
    }
    Write-Host 'Generating a fare for every downstream stop pair on every route from the complete route-distance schedule...'
    $mapFareCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $mapFarePath + '"'
    & $env:ComSpec /d /s /c $mapFareCommand
    if ($LASTEXITCODE -ne 0) {
        throw 'Route-distance fare population failed. Inspect the database before retrying.'
    }

    $fallbackFarePath = Join-Path $repoRoot 'docker\fill-remaining-route-fares.sql'
    if (-not (Test-Path -LiteralPath $fallbackFarePath)) { throw "Fallback fare SQL not found: $fallbackFarePath" }
    Write-Host 'Filling every remaining downstream stop pair on retained legacy routes...'
    $fallbackFareCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $fallbackFarePath + '"'
    & $env:ComSpec /d /s /c $fallbackFareCommand
    if ($LASTEXITCODE -ne 0) { throw 'Fallback route fare population failed.' }
    $routeCount = & $mysql @connectionArgs $DatabaseName -Nse "SELECT COUNT(*) FROM ROUTE"
    $routeCountExit = $LASTEXITCODE
    $routeStopCount = & $mysql @connectionArgs $DatabaseName -Nse "SELECT COUNT(*) FROM ROUTE_STOP"
    $routeStopCountExit = $LASTEXITCODE
    $expectedPairs = & $mysql @connectionArgs $DatabaseName -Nse "SELECT COALESCE(SUM(pair_count),0) FROM (SELECT COUNT(*)*(COUNT(*)-1)/2 AS pair_count FROM ROUTE_STOP GROUP BY route_id) route_pairs"
    $expectedPairsExit = $LASTEXITCODE
    $activeFares = & $mysql @connectionArgs $DatabaseName -Nse "SELECT COUNT(*) FROM (SELECT DISTINCT route_id,from_stop_id,to_stop_id FROM FARE WHERE effective_from<=CURDATE() AND (effective_to IS NULL OR effective_to>=CURDATE())) active_route_pairs"
    $activeFaresExit = $LASTEXITCODE
    $missingRoutes = & $mysql @connectionArgs $DatabaseName -Nse "SELECT COUNT(*) FROM ROUTE r WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=r.route_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE()))"
    $missingRoutesExit = $LASTEXITCODE
    $missingPairs = & $mysql @connectionArgs $DatabaseName -Nse "SELECT COUNT(*) FROM ROUTE_STOP a JOIN ROUTE_STOP b ON b.route_id=a.route_id AND b.stop_order>a.stop_order WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=a.route_id AND f.from_stop_id=a.stop_id AND f.to_stop_id=b.stop_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE()))"
    $missingPairsExit = $LASTEXITCODE
    $invalidFares = & $mysql @connectionArgs $DatabaseName -Nse "SELECT COUNT(*) FROM FARE WHERE effective_from<=CURDATE() AND (effective_to IS NULL OR effective_to>=CURDATE()) AND (approved_fare IS NULL OR approved_fare<=0 OR distance_km IS NULL OR distance_km<=0)"
    $invalidFaresExit = $LASTEXITCODE
    if ($routeCountExit -ne 0 -or $routeStopCountExit -ne 0 -or $expectedPairsExit -ne 0 -or $activeFaresExit -ne 0 -or $missingRoutesExit -ne 0 -or $missingPairsExit -ne 0 -or $invalidFaresExit -ne 0 -or [int]$invalidFares -ne 0 -or [int]$routeCount -lt 150 -or [int]$routeStopCount -lt 2672 -or [int]$activeFares -ne [int]$expectedPairs -or [int]$missingRoutes -ne 0 -or [int]$missingPairs -ne 0) {
        throw "Fare coverage failed. Routes=$routeCount (minimum 150 populated routes); route-stop links=$routeStopCount (minimum 2672); active fares=$activeFares; expected downstream pairs=$expectedPairs; routes without fares=$missingRoutes; stop pairs without fares=$missingPairs; invalid fares=$invalidFares."
    }
    Write-Host "Verified: $routeCount routes, $routeStopCount route-stop links, and $activeFares active fares; every downstream stop pair is covered."

    $evidenceSource = Join-Path $repoRoot 'assets\\course-evidence'
    $uploadPath = Join-Path $repoRoot 'storage\\uploads'
    New-Item -ItemType Directory -Force -Path $uploadPath | Out-Null
    if (Test-Path -LiteralPath $evidenceSource) {
        Get-ChildItem -LiteralPath $evidenceSource -Filter 'course-evidence-*.jpg' -File | ForEach-Object {
            $target = Join-Path $uploadPath $_.Name
            if (-not (Test-Path -LiteralPath $target)) {
                Copy-Item -LiteralPath $_.FullName -Destination $target
            }
        }
    }

    $crudTestPath = Join-Path $repoRoot 'scripts\\test-crud-all-tables.sql'
    if (-not (Test-Path -LiteralPath $crudTestPath)) {
        throw "All-table CRUD test SQL not found: $crudTestPath"
    }
    Write-Host 'Running transactional INSERT, SELECT, UPDATE, and DELETE tests on all ten tables...'
    $crudTestCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $crudTestPath + '"'
    & $env:ComSpec /d /s /c $crudTestCommand
    if ($LASTEXITCODE -ne 0) {
        throw 'At least one table failed its CRUD integration test.'
    }

    $verification = @"
SELECT 'USER' AS table_name, COUNT(*) AS row_count FROM `USER`
UNION ALL SELECT 'BUS_OPERATOR', COUNT(*) FROM BUS_OPERATOR
UNION ALL SELECT 'BUS', COUNT(*) FROM BUS
UNION ALL SELECT 'ROUTE', COUNT(*) FROM ROUTE
UNION ALL SELECT 'STOP', COUNT(*) FROM STOP
UNION ALL SELECT 'ROUTE_STOP', COUNT(*) FROM ROUTE_STOP
UNION ALL SELECT 'FARE', COUNT(*) FROM FARE
UNION ALL SELECT 'ACTIVE ROUTE FARES', COUNT(*) FROM FARE WHERE fare_basis='Route distance Tk 2.70/km' AND effective_from<=CURDATE() AND (effective_to IS NULL OR effective_to>=CURDATE())
UNION ALL SELECT 'COMPLAINT', COUNT(*) FROM COMPLAINT
UNION ALL SELECT 'COMPLAINT_PHOTO', COUNT(*) FROM COMPLAINT_PHOTO
UNION ALL SELECT 'COMPLAINT_REVIEW', COUNT(*) FROM COMPLAINT_REVIEW;
"@
    Write-Host 'SQL verification counts:'
    & $mysql @connectionArgs $DatabaseName -e $verification
    if ($LASTEXITCODE -ne 0) {
        throw 'Import completed, but the verification SELECT queries failed.'
    }
    Write-Host 'Schema import, route and fare population, all ten tables, and SQL verification completed.'
}
finally {
    if (Test-Path -LiteralPath $tempSql) {
        Remove-Item -LiteralPath $tempSql -Force
    }
    $env:MYSQL_PWD = $previousMysqlPassword
}
