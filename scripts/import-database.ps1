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

    # The approved schema uses VARCHAR(20) for BUS.bus_number. Normalize its
    # overlength sample identifiers in this temporary import copy only.
    $sql = $sql.Replace('Dhaka Metro-BA-11-1234', 'BA-11-1234')
    $sql = $sql.Replace('Dhaka Metro-BA-11-5678', 'BA-11-5678')
    $sql = $sql.Replace('Dhaka Metro-HA-13-4321', 'HA-13-4321')
    $sql = $sql.Replace('Dhaka Metro-CHA-15-9876', 'CHA-15-9876')

    [IO.File]::WriteAllText($tempSql, $sql, (New-Object Text.UTF8Encoding($false)))

    Write-Host "Importing approved schema into '$DatabaseName' using SQL..."
    $schemaCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' < "' + $tempSql + '"'
    & $env:ComSpec /d /s /c $schemaCommand
    if ($LASTEXITCODE -ne 0) {
        throw 'SQL import failed. The database may contain a partial import; inspect it before retrying.'
    }

    $catalogPath = Join-Path $repoRoot 'docker\real-dhaka-routes.sql'
    if (-not (Test-Path -LiteralPath $catalogPath)) {
        throw "Source-listed Dhaka route catalogue SQL not found: $catalogPath"
    }

    Write-Host 'Applying source-listed Dhaka route catalogue and removing known legacy demo rows using SQL...'
    $catalogCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $catalogPath + '"'
    & $env:ComSpec /d /s /c $catalogCommand
    if ($LASTEXITCODE -ne 0) {
        throw 'Dhaka route catalogue SQL failed. Inspect the database before retrying.'
    }

    $curatedPath = Join-Path $repoRoot 'docker\curated-dhaka-routes.sql'
    if (-not (Test-Path -LiteralPath $curatedPath)) {
        throw "Curated Dhaka route catalogue SQL not found: $curatedPath"
    }
    Write-Host 'Applying curated 50-route dataset with ordered stop sequences...'
    $curatedCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $curatedPath + '"'
    & $env:ComSpec /d /s /c $curatedCommand
    if ($LASTEXITCODE -ne 0) {
        throw 'Curated Dhaka route catalogue SQL failed. Inspect the database before retrying.'
    }

    $verification = @"
SELECT 'USER' AS table_name, COUNT(*) AS row_count FROM `USER`
UNION ALL SELECT 'BUS_OPERATOR', COUNT(*) FROM BUS_OPERATOR
UNION ALL SELECT 'BUS', COUNT(*) FROM BUS
UNION ALL SELECT 'ROUTE', COUNT(*) FROM ROUTE
UNION ALL SELECT 'STOP', COUNT(*) FROM STOP
UNION ALL SELECT 'ROUTE_STOP', COUNT(*) FROM ROUTE_STOP
UNION ALL SELECT 'FARE', COUNT(*) FROM FARE
UNION ALL SELECT 'COMPLAINT', COUNT(*) FROM COMPLAINT
UNION ALL SELECT 'COMPLAINT_PHOTO', COUNT(*) FROM COMPLAINT_PHOTO
UNION ALL SELECT 'COMPLAINT_REVIEW', COUNT(*) FROM COMPLAINT_REVIEW;
"@
    Write-Host 'SQL verification counts:'
    & $mysql @connectionArgs $DatabaseName -e $verification
    if ($LASTEXITCODE -ne 0) {
        throw 'Import completed, but the verification SELECT queries failed.'
    }
    Write-Host 'Schema import, real route catalogue load, and SQL verification completed.'
}
finally {
    if (Test-Path -LiteralPath $tempSql) {
        Remove-Item -LiteralPath $tempSql -Force
    }
    $env:MYSQL_PWD = $previousMysqlPassword
}
