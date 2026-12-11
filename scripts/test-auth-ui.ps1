$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$app = Get-Content (Join-Path $root "public\app.js") -Raw
$api = Get-Content (Join-Path $root "public\api.php") -Raw
$css = Get-Content (Join-Path $root "public\styles.css") -Raw

$checks = @(
    @{ Name = "Signup phone field is visibly required"; Pattern = 'name="phone"[^>]*aria-required="true"[^>]*required'; Text = $app },
    @{ Name = "Signup phone value is required by PHP"; Pattern = 'required_string\(\$data, ''phone'', 15\)'; Text = $api },
    @{ Name = "Signup includes a confirmation password field"; Pattern = 'id: "authConfirmPassword", name: "confirm_password"'; Text = $app },
    @{ Name = "Both signup password fields require at least ten characters"; Pattern = 'minLength: 10'; Text = $app },
    @{ Name = "Password length guidance is displayed"; Pattern = '10–200 characters'; Text = $app },
    @{ Name = "Guidance explains there is no forced character mix"; Pattern = 'no required uppercase letter, number, or special symbol'; Text = $app },
    @{ Name = "Frontend blocks mismatched confirmation"; Pattern = 'confirmation\.setCustomValidity[\s\S]{0,180}password\.value !== confirmation\.value'; Text = $app },
    @{ Name = "Backend requires confirmation password"; Pattern = '\$confirmPassword\s*=\s*input_text\(\$data\[''confirm_password''\]'; Text = $api },
    @{ Name = "Backend rejects mismatched confirmation"; Pattern = 'hash_equals\(\$password,\s*\$confirmPassword\)'; Text = $api },
    @{ Name = "Password eye has a visible Show/Hide label"; Pattern = 'class="password-toggle-label">Show</span>'; Text = $app },
    @{ Name = "Password eye controls have visible styling"; Pattern = 'min-width: 78px;[\s\S]{0,180}background: #f7faf8'; Text = $css },
    @{ Name = "Create-new-account action exists"; Pattern = 'Create new account'; Text = $app }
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
