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
if ($DatabaseName -notmatch '^[A-Za-z0-9_]+$') { throw 'DatabaseName may contain only letters, digits, and underscores.' }

$repoRoot = Split-Path -Parent $PSScriptRoot
$sqlPath = Join-Path $repoRoot 'fare_dispute_redressal.sql'
$crudPath = Join-Path $repoRoot 'scripts\test-crud-all-tables.sql'
$assertPath = Join-Path $repoRoot 'scripts\assert-database-schema.sql'
if (-not (Test-Path -LiteralPath $sqlPath)) { throw "Authoritative SQL file not found: $sqlPath" }
if (-not (Test-Path -LiteralPath $crudPath)) { throw "CRUD test file not found: $crudPath" }
if (-not (Test-Path -LiteralPath $assertPath)) { throw "Schema assertion file not found: $assertPath" }

$mysql = 'C:\xampp\mysql\bin\mysql.exe'
if (-not (Test-Path -LiteralPath $mysql)) {
    $mysqlCommand = Get-Command mysql -ErrorAction SilentlyContinue
    if ($mysqlCommand) { $mysql = $mysqlCommand.Source }
    else { throw 'mysql.exe was not found. Start XAMPP MySQL or add mysql.exe to PATH.' }
}

$previousMysqlPassword = $env:MYSQL_PWD
$tempSql = Join-Path ([IO.Path]::GetTempPath()) ("fareline-import-" + [guid]::NewGuid().ToString('N') + '.sql')
try {
    $env:MYSQL_PWD = [string]$Password
    $connectionArgs = @('--default-character-set=utf8mb4', '--protocol=TCP', '-h', $HostName, '-P', [string]$Port, '-u', $User)
    $exists = & $mysql @connectionArgs -Nse "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name = '$DatabaseName'"
    if ($LASTEXITCODE -ne 0) { throw 'Could not connect to MySQL. Check host, port, username, and password.' }
    if ([int]$exists -gt 0 -and -not $Force) {
        throw "Database '$DatabaseName' already exists. Nothing was changed. Use -Force only when you intentionally want to recreate it from fare_dispute_redressal.sql."
    }

    $sql = [IO.File]::ReadAllText($sqlPath)
    $sql = $sql.Replace('fare_dispute_db', $DatabaseName)
    [IO.File]::WriteAllText($tempSql, $sql, (New-Object Text.UTF8Encoding($false)))
    Write-Host "Importing the complete database from fare_dispute_redressal.sql into '$DatabaseName'..."
    $command = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' < "' + $tempSql + '"'
    & $env:ComSpec /d /s /c $command
    if ($LASTEXITCODE -ne 0) { throw 'fare_dispute_redressal.sql import failed. Inspect the target database before retrying.' }

    Write-Host 'Running INSERT, SELECT, UPDATE, and DELETE tests across all ten tables...'
    $crudCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $crudPath + '"'
    & $env:ComSpec /d /s /c $crudCommand
    if ($LASTEXITCODE -ne 0) { throw 'At least one table failed the CRUD integration test.' }

    Write-Host 'Asserting the canonical schema, all sample tables, and fare coverage...'
    $assertCommand = '"' + $mysql + '" ' + ($connectionArgs -join ' ') + ' ' + $DatabaseName + ' < "' + $assertPath + '"'
    & $env:ComSpec /d /s /c $assertCommand
    if ($LASTEXITCODE -ne 0) { throw 'The canonical schema or sample-data assertions failed.' }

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
SELECT COUNT(*) AS missing_downstream_fares FROM ROUTE_STOP a JOIN ROUTE_STOP b ON b.route_id=a.route_id AND b.stop_order>a.stop_order WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=a.route_id AND f.from_stop_id=a.stop_id AND f.to_stop_id=b.stop_id AND f.effective_from<=CURDATE() AND (f.effective_to IS NULL OR f.effective_to>=CURDATE()));
"@
    Write-Host 'Final SQL verification:'
    & $mysql @connectionArgs $DatabaseName -e $verification
    if ($LASTEXITCODE -ne 0) { throw 'SQL verification queries failed.' }
    Write-Host 'Complete single-file SQL import and all ten CRUD tests passed.'
}
finally {
    if (Test-Path -LiteralPath $tempSql) { Remove-Item -LiteralPath $tempSql -Force }
    $env:MYSQL_PWD = $previousMysqlPassword
}
