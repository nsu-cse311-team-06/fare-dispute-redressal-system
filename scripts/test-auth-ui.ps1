$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$app = Get-Content (Join-Path $root "public\app.js") -Raw
$api = Get-Content (Join-Path $root "public\api.php") -Raw

$checks = @(
    @{ Name = "Signup phone field is visibly required"; Pattern = 'name="phone"[^>]*required|name="phone"[^>]*aria-required="true"' ; Text = $app },
    @{ Name = "Signup phone value is required by PHP"; Pattern = 'required_string\(\$data, ''phone'', 15\)' ; Text = $api },
    @{ Name = "Password visibility control exists"; Pattern = 'data-action="toggle-password"' ; Text = $app },
    @{ Name = "Create-new-account action exists"; Pattern = 'Create new account' ; Text = $app },
    @{ Name = "Both auth modes expose a mode-switch action"; Pattern = 'data-action="auth-mode"' ; Text = $app }
)

$failed = 0
foreach ($check in $checks) {
    if ($check.Text -match $check.Pattern) {
        Write-Host ("PASS  " + $check.Name) -ForegroundColor Green
    } else {
        Write-Host ("FAIL  " + $check.Name) -ForegroundColor Red
        $failed++
    }
}
if ($failed -gt 0) {
    throw "$failed authentication UI check(s) failed."
}
Write-Host "AUTH_UI_TESTS=PASS" -ForegroundColor Green
