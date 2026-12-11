$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$app = Get-Content (Join-Path $root "public\app.js") -Raw
$api = Get-Content (Join-Path $root "public\api.php") -Raw
$css = Get-Content (Join-Path $root "public\styles.css") -Raw
$index = Get-Content (Join-Path $root "public\index.html") -Raw
$builder = Get-Content (Join-Path $root "scripts\build-pages-preview.py") -Raw
$entrypoint = Get-Content (Join-Path $root "docker\entrypoint.sh") -Raw

$checks = @(
    @{ Name = "Signup phone field requires an 11-digit Bangladesh mobile number"; Pattern = 'name="phone"[^>]*maxlength="11" minlength="11" pattern="01\[3-9\]\[0-9\]\{8\}"[^>]*aria-required="true"[^>]*required'; Text = $app },
    @{ Name = "Signup phone value is required by PHP"; Pattern = 'required_string\(\$data, ''phone'', 15\)'; Text = $api },
    @{ Name = "Signup includes a confirmation password field"; Pattern = 'id: "authConfirmPassword", name: "confirm_password"'; Text = $app },
    @{ Name = "Signup requires 8 to 64 character passwords"; Pattern = 'minLength: registering \? 8 : 1'; Text = $app },
    @{ Name = "Password length and character requirements are displayed"; Pattern = '8–64 characters[\s\S]{0,300}uppercase letter[\s\S]{0,100}lowercase letter[\s\S]{0,100}number[\s\S]{0,100}special character'; Text = $app },
    @{ Name = "Frontend blocks mismatched confirmation"; Pattern = 'confirmation\.setCustomValidity[\s\S]{0,180}password\.value !== confirmation\.value'; Text = $app },
    @{ Name = "Backend requires confirmation password"; Pattern = '\$confirmPassword\s*=\s*input_text\(\$data\[''confirm_password''\]'; Text = $api },
    @{ Name = "Backend rejects mismatched confirmation"; Pattern = 'hash_equals\(\$password,\s*\$confirmPassword\)'; Text = $api },
    @{ Name = "Password eye has a visible Show/Hide label"; Pattern = 'class="password-toggle-label">Show</span>'; Text = $app },
    @{ Name = "Password eye controls have visible styling"; Pattern = 'min-width: 78px;[\s\S]{0,180}background: #f7faf8'; Text = $css },
    @{ Name = "Both Sign in and Create new account controls are in the main header"; Pattern = 'id="accountButton"[\s\S]{0,250}id="createAccountButton"'; Text = $index },
    @{ Name = "Create account header button has a click handler"; Pattern = 'createAccountButton"\)\.addEventListener\("click"'; Text = $app },
    @{ Name = "Pages account actions route to the live registration and login screens"; Pattern = 'fareline-production\.up\.railway\.app/\?auth=(?:register|login)'; Text = $app },
    @{ Name = "Direct auth query parameter selects the requested form"; Pattern = 'requestedAuthMode === "login" \|\| requestedAuthMode === "register"'; Text = $app },
    @{ Name = "Frontend reads actual route records from API responses"; Pattern = 'state\.routes = results\[0\]\.items'; Text = $app },
    @{ Name = "Frontend reads actual fare records from API responses"; Pattern = 'state\.fares = results\[2\]\.items'; Text = $app },
    @{ Name = "Bus manager loads the operator lookup before rendering its form"; Pattern = 'if \(state\.manageResource === "buses"\) \{[\s\S]{0,160}request\("manage/operators"\)[\s\S]{0,100}state\.operators = lookup\.items'; Text = $app },
    @{ Name = "Homepage no longer hardcodes a fare formula"; Pattern = 'Tk 2\.70/km|Tk 10 minimum'; Text = $app; Negative = $true },
    @{ Name = "All form controls receive consistent Required and Optional markers"; Pattern = 'function decorateFormFields\(root\)[\s\S]{0,700}required-indicator[\s\S]{0,350}optional-indicator'; Text = $app },
    @{ Name = "Signup activates browser password complexity rules"; Pattern = 'requireComplexity: registering[\s\S]{0,180}describedBy:'; Text = $app },
    @{ Name = "Browser password pattern requires all four character classes"; Pattern = 'const complexityAttributes = requireComplexity[\s\S]{0,180}pattern='; Text = $app },
    @{ Name = "Passenger routes exclude incomplete stop and fare schedules"; Pattern = 'COUNT\(DISTINCT rs\.stop_id\)[\s\S]{0,650}NOT EXISTS\s*\('; Text = $api },
    @{ Name = "Admin route list exposes Ready and Draft state"; Pattern = 'route_summary\.missing_pair_count = 0[\s\S]{0,100}AS readiness'; Text = $api },
    @{ Name = "Passenger complaint form lists individual buses"; Pattern = 'const busOptions = state\.buses\.map\(\(bus\) =>[\s\S]{0,180}busLabel\(bus\)'; Text = $app },
    @{ Name = "Complaint records include bus registration and type"; Pattern = 'SELECT v\.\*, b\.bus_number, b\.bus_type'; Text = $api },
    @{ Name = "Admin bus management supports the real vehicle registration field"; Pattern = 'columns: \["operator_name", "bus_number", "bus_type"\][\s\S]{0,300}key: "bus_number"'; Text = $app },
    @{ Name = "Admin API validates different route origin and destination"; Pattern = 'Origin and destination must be different'; Text = $api },
    @{ Name = "Pages preview copy contains no stale hardcoded database totals"; Pattern = '150 Dhaka routes|2,672 ordered route-stop|11 December 2026'; Text = $builder; Negative = $true },
    @{ Name = "Incomplete routes are treated as drafts instead of preventing startup"; Pattern = 'draft_routes=\$\(mysql_admin'; Text = $entrypoint },
    @{ Name = "Incomplete route pairs are non-blocking while the passenger API filters them"; Pattern = '\|\| \[ "\$missing_pairs" != "0" \]'; Text = $entrypoint; Negative = $true }
)

$failed = 0
foreach ($check in $checks) {
    $matched = $check.Text -match $check.Pattern
    if ($check.Negative) { $matched = -not $matched }
    if ($matched) {
        Write-Host ("PASS  " + $check.Name) -ForegroundColor Green
    } else {
        Write-Host ("FAIL  " + $check.Name) -ForegroundColor Red
        $failed++
    }
}

if ($app.Contains('join(" ? ")')) {
    Write-Host "FAIL  Route sequence contains the old question-mark placeholder" -ForegroundColor Red
    $failed++
} else {
    Write-Host "PASS  Route sequence contains no question-mark placeholder" -ForegroundColor Green
}
$mainCacheBusted = ($index -match 'href="styles\.css\?v=[^"]+"') -and ($index -match 'src="app\.js\?v=[^"]+"')
if ($mainCacheBusted) {
    Write-Host "PASS  Main app uses versioned JS and CSS asset URLs" -ForegroundColor Green
} else {
    Write-Host "FAIL  Main app uses versioned JS and CSS asset URLs" -ForegroundColor Red
    $failed++
}

$pagesAssetsVersioned = ($builder -match 're\.subn\([\s\S]{0,180}href="styles\\.css\\\?v=') -and
    ($builder -match 're\.subn\([\s\S]{0,180}src="app\\.js\\\?v=') -and
    ($builder -match 'f''href="styles\.css\?v=\{version\}"''') -and
    ($builder -match 'f''src="app\.js\?v=\{version\}"''')
if ($pagesAssetsVersioned) {
    Write-Host "PASS  Pages builder rewrites both asset URLs with the deployment version" -ForegroundColor Green
} else {
    Write-Host "FAIL  Pages builder rewrites both asset URLs with the deployment version" -ForegroundColor Red
    $failed++
}

if ($failed -gt 0) {
    throw "$failed authentication/UI regression check(s) failed."
}
Write-Host "AUTH_UI_TESTS=PASS" -ForegroundColor Green
