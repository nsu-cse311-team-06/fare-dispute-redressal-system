$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$app = Get-Content (Join-Path $root "public\app.js") -Raw
$api = Get-Content (Join-Path $root "public\api.php") -Raw
$bootstrap = Get-Content (Join-Path $root "src\bootstrap.php") -Raw
$css = Get-Content (Join-Path $root "public\styles.css") -Raw
$index = Get-Content (Join-Path $root "public\index.html") -Raw
$favicon = Get-Content (Join-Path $root "public\favicon.svg") -Raw
$builder = Get-Content (Join-Path $root "scripts\build-pages-preview.py") -Raw
$pagesApp = Get-Content (Join-Path $root "pages-preview\app.js") -Raw
$pagesIndex = Get-Content (Join-Path $root "pages-preview\index.html") -Raw
$entrypoint = Get-Content (Join-Path $root "docker\entrypoint.sh") -Raw

$checks = @(
    @{ Name = "Signup phone field requires an 11-digit Bangladesh mobile number"; Pattern = 'name="phone"[^>]*maxlength="11" minlength="11" pattern="01\[3-9\]\[0-9\]\{8\}"[^>]*aria-required="true"[^>]*required'; Text = $app },
    @{ Name = "Signup and account phone value is required by the PHP API"; Pattern = 'required_bd_phone\(\$data\)'; Text = $api },
    @{ Name = "Backend rejects a missing phone number"; Pattern = 'function required_bd_phone\([\s\S]{0,180}required_string\(\$data,\s*\$key,\s*15\)'; Text = $bootstrap },
    @{ Name = "Signup includes a confirmation password field"; Pattern = 'id: "authConfirmPassword", name: "confirm_password"'; Text = $app },
    @{ Name = "Signup requires 8 to 64 character passwords"; Pattern = 'minLength: registering \? 8 : 1'; Text = $app },
    @{ Name = "Password length and character requirements are displayed"; Pattern = '8–64 characters[\s\S]{0,300}uppercase letter[\s\S]{0,100}lowercase letter[\s\S]{0,100}number[\s\S]{0,100}special character'; Text = $app },
    @{ Name = "Frontend blocks mismatched confirmation"; Pattern = 'confirmation\.setCustomValidity[\s\S]{0,180}password\.value !== confirmation\.value'; Text = $app },
    @{ Name = "Backend requires confirmation password"; Pattern = 'confirm_password'; Text = $bootstrap },
    @{ Name = "Backend rejects mismatched confirmation"; Pattern = 'function validated_password_pair\(array \$data\): string[\s\S]{0,900}hash_equals\(\$password,\s*\$confirmation\)'; Text = $bootstrap },
    @{ Name = "Password eye has a visible Show/Hide label"; Pattern = 'class="password-toggle-label">Show</span>'; Text = $app },
    @{ Name = "Password eye controls have visible styling"; Pattern = 'min-width: 78px;[\s\S]{0,180}background: #f7faf8'; Text = $css },
    @{ Name = "Both Sign in and Create new account controls are in the main header"; Pattern = 'id="accountButton"[\s\S]{0,450}id="createAccountButton"'; Text = $index },
    @{ Name = "Create account header button has a click handler"; Pattern = 'createAccountButton"\)\.addEventListener\("click"'; Text = $app },
    @{ Name = "Pages account actions route to the live registration and login screens"; Pattern = 'fareline-production\.up\.railway\.app/\?auth=(?:register|login)'; Text = $app },
    @{ Name = "Direct auth query parameter selects the requested form"; Pattern = 'requestedAuthMode === "login" \|\| requestedAuthMode === "register"'; Text = $app },
    @{ Name = "Frontend reads actual route records from API responses"; Pattern = 'state\.routes = routes\.items[\s\S]{0,120}state\.routeStops = routeStops\.items'; Text = $app },
    @{ Name = "Frontend reads actual fare records from API responses"; Pattern = 'state\.fares = items[\s\S]{0,120}return items'; Text = $app },
    @{ Name = "Bus manager loads the operator lookup before rendering its form"; Pattern = 'if \(state\.manageResource === "buses"\) \{[\s\S]{0,160}request\("manage/operators"\)[\s\S]{0,100}state\.operators = lookup\.items'; Text = $app },
    @{ Name = "Expensive admin route-readiness metadata is fetched only on route-dependent forms"; Pattern = 'async function managePage\(\)[\s\S]{0,240}state\.manageResource\)\) \{[\s\S]{0,120}request\("manage/routes"\)'; Text = $app },
    @{ Name = "Initial lookup loads route data without waiting for fares, buses, or stops"; Pattern = 'async function loadLookups\(\)[\s\S]{0,500}request\("routes"\)[\s\S]{0,100}request\("route-stops"\)[\s\S]{0,220}state\.routes = routes\.items[\s\S]{0,120}state\.routeStops = routeStops\.items'; Text = $app },
    @{ Name = "Fare catalogue is requested only when Fare lookup is opened"; Pattern = 'else if \(state\.page === "fares"\) \{[\s\S]{0,300}loadFares\(\)'; Text = $app },
    @{ Name = "Default fare list computes ordered stop-pair coverage once"; Pattern = 'route_stop_summary AS[\s\S]+?route_pair_coverage AS[\s\S]+?rpc\.required_pair_count = rpc\.active_pair_count'; Text = $api },
    @{ Name = "Bus catalogue is requested only for passenger complaint and case pages"; Pattern = 'state\.user\?\.role === "Passenger" && !lookupPromises\.buses[\s\S]{0,180}loadBuses\(\)'; Text = $app },

    @{ Name = "Homepage no longer hardcodes a fare formula"; Pattern = 'Tk 2\.70/km|Tk 10 minimum'; Text = $app; Negative = $true },
    @{ Name = "All form controls receive consistent Required and Optional markers"; Pattern = 'function decorateFormFields\(root\)[\s\S]{0,700}required-indicator[\s\S]{0,350}optional-indicator'; Text = $app },
    @{ Name = "Page navigation resets scroll so sticky headers cannot cover controls"; Pattern = 'function setPage\(page\)[\s\S]{0,160}window\.scrollTo\(0, 0\)'; Text = $app },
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
    @{ Name = "Operator name mirrors the API 100-character limit"; Pattern = 'key: "operator_name", label: "Operator name", required: true, maxLength: 100'; Text = $app },
    @{ Name = "Optional operator phone mirrors the API 15-character limit"; Pattern = 'key: "contact_phone", label: "Contact phone", type: "tel", maxLength: 15'; Text = $app },
    @{ Name = "Route fields mirror the API 100-character limits"; Pattern = 'key: "route_name", label: "Route name", required: true, maxLength: 100[\s\S]{0,100}key: "origin", label: "Origin", required: true, maxLength: 100[\s\S]{0,100}key: "destination", label: "Destination", required: true, maxLength: 100'; Text = $app },
    @{ Name = "Stop fields mirror the API 100-character limits"; Pattern = 'key: "stop_name", label: "Stop name", required: true, maxLength: 100[\s\S]{0,100}key: "area", label: "Area", maxLength: 100'; Text = $app },
    @{ Name = "Tracking email mirrors the API 100-character limit"; Pattern = 'name="email" type="email" maxlength="100" required'; Text = $app },
    @{ Name = "Optional labels use the same Optional indicator instead of parenthetical text"; Pattern = 'Effective to \(optional\)|Ticket or journey photo \(optional\)'; Text = $app; Negative = $true },
    @{ Name = "Active navigation exposes the current page to assistive technology"; Pattern = 'item\.setAttribute\("aria-current", "page"\)'; Text = $app },
    @{ Name = "Page navigation refreshes the assistive-technology current-page state"; Pattern = 'function setPage\(page\)[\s\S]{0,500}updateNavigationState\(\);'; Text = $app },
    @{ Name = "Data tables expose column headers to screen readers"; Pattern = 'header\.setAttribute\("scope", "col"\)'; Text = $app },
    @{ Name = "Rendered pages apply accessible table-header semantics"; Pattern = 'decorateTableHeaders\(app\)'; Text = $app },
    @{ Name = "Evidence photos are validated before complaint creation"; Pattern = 'function validateEvidencePhoto\(photo\)[\s\S]{0,250}photo\.size > 5 \* 1024 \* 1024[\s\S]{0,250}!\["image/jpeg", "image/png", "image/webp"\]\.includes\(photo\.type\)'; Text = $app },
    @{ Name = "Complaint submission validates the chosen photo before any save request"; Pattern = 'const photo = form\.elements\.photo\.files\[0\];\s*validateEvidencePhoto\(photo\);'; Text = $app },
    @{ Name = "Evidence upload message matches the 5 MB inclusive limit"; Pattern = 'Evidence images must be 5 MB or smaller'; Text = $api },
    @{ Name = "Evidence file input describes the accepted formats and limit"; Pattern = 'aria-describedby="complaintPhotoHint"[\s\S]{0,150}id="complaintPhotoHint" class="form-hint">JPEG, PNG, or WebP; 5 MB or smaller'; Text = $app },
    @{ Name = "Password reveal control identifies the password field it controls"; Pattern = 'data-action="toggle-password" data-target="\$\{id\}" aria-controls="\$\{id\}"'; Text = $app },

    @{ Name = "Password controls use a valid associated label without nesting a button inside it"; Pattern = '<div class="field span-2">\s*<label for="\$\{id\}">[\s\S]{0,350}<button class="password-toggle"'; Text = $app },
    @{ Name = "Form submissions announce busy state and prevent duplicate submission"; Pattern = 'form\.setAttribute\("aria-busy", "true"\)[\s\S]{0,200}submitButton\.disabled = true[\s\S]{0,150}submitButton\.textContent = "Please wait'; Text = $app },
    @{ Name = "Admin section controls expose their selected state"; Pattern = 'admin-tabs" role="group" aria-label="Admin desk sections"[\s\S]{0,200}aria-pressed="\$\{requestedTab === key\}"'; Text = $app },
    @{ Name = "Admin tab rendering discards stale asynchronous results"; Pattern = 'const requestedPage = state\.page;[\s\S]{0,1200}state\.adminTab !== requestedTab[\s\S]{0,180}return;'; Text = $app },
    @{ Name = "Admin data selectors expose their selected state"; Pattern = 'admin-tabs" role="group" aria-label="Manage data type"[\s\S]{0,200}aria-pressed="\$\{state\.manageResource === key\}"'; Text = $app },
    @{ Name = "Admin table column names use consistent title casing"; Pattern = 'operator_name: "Operator"[\s\S]{0,800}destination_stop: "Destination stop"'; Text = $app },
    @{ Name = "Admin row actions have contextual accessible names"; Pattern = 'aria-label="Edit \$\{escapeHtml\(config\.singular\)\}:[\s\S]{0,250}aria-label="Delete \$\{escapeHtml\(config\.singular\)\}:'; Text = $app },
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

$manageTabHandler = [regex]::Match($app, 'else if \(action === "manage-tab"\) \{([\s\S]*?)\n    \} else if').Groups[1].Value
$manageSubmitHandler = [regex]::Match($app, 'else if \(form\.id === "manageForm"\) \{([\s\S]*?)\n    \}\s*\n  \} catch').Groups[1].Value
$resourceRefreshIsScoped = ($manageTabHandler -notmatch 'loadLookups\(') -and
    ($manageSubmitHandler -match 'refreshLookupsAfterManage\(changedResource\)')
if ($resourceRefreshIsScoped) {
    Write-Host "PASS  Admin tab navigation and saves use targeted lookup refreshes" -ForegroundColor Green
} else {
    Write-Host "FAIL  Admin tab navigation and saves use targeted lookup refreshes" -ForegroundColor Red
    $failed++
}

$fareCatalogueRefreshIsDeferred = $app -match 'resource === "fares"[\s\S]{0,250}lookupPromises\.fares = null;[\s\S]{0,100}state\.fares = \[\]'
if ($fareCatalogueRefreshIsDeferred) {
    Write-Host "PASS  Fare edits defer the passenger catalogue reload until Fare lookup is opened" -ForegroundColor Green
} else {
    Write-Host "FAIL  Fare edits defer the passenger catalogue reload until Fare lookup is opened" -ForegroundColor Red
    $failed++
}

$faviconValid = ($index -match 'rel="icon" type="image/svg\+xml" href="favicon\.svg') -and
    ($favicon -match '<svg') -and ($favicon -match '#102f2d') -and ($favicon -match '#a4c73e')
if ($faviconValid) {
    Write-Host "PASS  Site declares a valid branded SVG favicon" -ForegroundColor Green
} else {
    Write-Host "FAIL  Site declares a valid branded SVG favicon" -ForegroundColor Red
    $failed++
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

$pagesFaviconIncluded = $builder -match 'shutil\.copy2\(ROOT / "public" / "favicon\.svg", SITE / "favicon\.svg"\)'
if ($pagesFaviconIncluded) {
    Write-Host "PASS  Pages preview includes the branded favicon asset" -ForegroundColor Green
} else {
    Write-Host "FAIL  Pages preview includes the branded favicon asset" -ForegroundColor Red
    $failed++
}

$pagesOverviewAssets = ($builder -match 'SOURCE / "index\.html"') -and
    ($builder -match 'shutil\.copy2\(SOURCE / "styles\.css", SITE / "styles\.css"\)') -and
    ($builder -match 'shutil\.copy2\(SOURCE / "app\.js", SITE / "app\.js"\)') -and
    ($builder -match 'shutil\.copy2\(ROOT / "public" / "favicon\.svg", SITE / "favicon\.svg"\)') -and
    ($pagesApp -match 'fetch\(API_BASE') -and
    ($pagesApp -match 'fetchItems\("routes"\)') -and
    ($pagesApp -match 'fetchItems\("stops"\)') -and
    ($pagesApp -match 'fetchItems\("fares"\)') -and
    ($pagesApp -match 'setInterval\(refreshCatalogue, 30000\)') -and
    ($pagesIndex -notmatch 'Achim Paribahan|Tk 63\.18|__FARE_CARDS__') -and
    ($builder -notmatch 'shutil\.copy2\([^\r\n]*live-data\.json')
if ($pagesOverviewAssets) {
    Write-Host "PASS  Pages builder publishes a static shell with live database queries and no catalogue snapshot" -ForegroundColor Green
} else {
    Write-Host "FAIL  Pages builder publishes a static shell with live database queries and no catalogue snapshot" -ForegroundColor Red
    $failed++
}

$mainLiveRefresh = ($app -match 'async function refreshLiveCatalogue\(\)') -and
    ($app -match 'setInterval\(\(\) => \{[\s\S]{0,140}refreshLiveCatalogue\(\)[\s\S]{0,100}30000\)') -and
    ($app -match 'window\.addEventListener\("focus", refreshLiveCatalogue\)') -and
    ($app -match 'form\.dataset\.dirty = "true"')
if ($mainLiveRefresh) {
    Write-Host "PASS  Main Fareline catalogue refreshes from the API without replacing an edited Admin form" -ForegroundColor Green
} else {
    Write-Host "FAIL  Main Fareline catalogue refreshes from the API without replacing an edited Admin form" -ForegroundColor Red
    $failed++
}

$allVisibleDataRefresh = ($app -match 'state\.page === "cases"') -and
    ($app -match 'state\.adminTab === "reviews"') -and
    ($app -match 'state\.trackLookup') -and
    ($app -match 'document\.querySelector\("dialog\[open\]"\)') -and
    ($app -match 'activeForm\.dataset\.dirty === "true"')
if ($allVisibleDataRefresh) {
    Write-Host "PASS  Complaint, tracking and review views re-query MySQL while open without interrupting forms or dialogs" -ForegroundColor Green
} else {
    Write-Host "FAIL  Complaint, tracking and review views re-query MySQL while open without interrupting forms or dialogs" -ForegroundColor Red
    $failed++
}

$motionTokens = ($css -match '--ease-out: cubic-bezier\(0\.23, 1, 0\.32, 1\)') -and
    ($css -match '--motion-fast: 120ms') -and ($css -match '--motion-ui: 180ms')
if ($motionTokens) {
    Write-Host "PASS  App motion uses the shared short-duration easing tokens" -ForegroundColor Green
} else {
    Write-Host "FAIL  App motion uses the shared short-duration easing tokens" -ForegroundColor Red
    $failed++
}

$toastFeedback = ($css -match '\.toast\.toast-visible\s*\{[\s\S]{0,160}opacity: 1[\s\S]{0,100}translateY\(0\)') -and
    ($app -match 'announce\.exitTimer[\s\S]{0,150}toast\.hidden = true')
if ($toastFeedback) {
    Write-Host "PASS  Toast feedback has an interruptible entrance and timed exit" -ForegroundColor Green
} else {
    Write-Host "FAIL  Toast feedback has an interruptible entrance and timed exit" -ForegroundColor Red
    $failed++
}

$dialogMotion = ($css -match 'dialog\[open\][\s\S]{0,250}opacity: 1[\s\S]{0,150}translateY\(0\)') -and
    ($css -match '@starting-style\s*\{\s*dialog\[open\]') -and
    ($css -match 'dialog::backdrop[\s\S]{0,160}transition: background-color')
if ($dialogMotion) {
    Write-Host "PASS  Dialogs use a short spatial entrance and a matched backdrop transition" -ForegroundColor Green
} else {
    Write-Host "FAIL  Dialogs use a short spatial entrance and a matched backdrop transition" -ForegroundColor Red
    $failed++
}

$hoverMotionGated = ($css -match '@media \(hover: hover\) and \(pointer: fine\)\s*\{\s*\.button:not\(\.button-quiet\):hover') -and
    ($css -match '@media \(hover: hover\) and \(pointer: fine\)\s*\{\s*\.feature-card:hover')
if ($hoverMotionGated) {
    Write-Host "PASS  Lift interactions are gated to fine hover pointers" -ForegroundColor Green
} else {
    Write-Host "FAIL  Lift interactions are gated to fine hover pointers" -ForegroundColor Red
    $failed++
}

$reducedMotionComplete = ($css -match '@media \(prefers-reduced-motion: reduce\)') -and
    ($css -match '\.toast, \.toast\.toast-visible\s*\{\s*transform: none;') -and
    ($css -match 'dialog, dialog\[open\]\s*\{\s*transform: none;')
if ($reducedMotionComplete) {
    Write-Host "PASS  Reduced motion removes spatial travel from toast and dialog feedback" -ForegroundColor Green
} else {
    Write-Host "FAIL  Reduced motion removes spatial travel from toast and dialog feedback" -ForegroundColor Red
    $failed++
}

if ($failed -gt 0) {
    throw "$failed authentication/UI regression check(s) failed."
}
Write-Host "AUTH_UI_TESTS=PASS" -ForegroundColor Green
