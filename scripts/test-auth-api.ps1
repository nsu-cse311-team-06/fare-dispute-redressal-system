$ErrorActionPreference = "Stop"
$php = "C:\xampp\php\php.exe"
$public = Join-Path (Split-Path -Parent $PSScriptRoot) "public"
$port = 18127
$server = $null
$handler = $null
$client = $null

try {
    Add-Type -AssemblyName System.Net.Http
    $server = Start-Process -FilePath $php -ArgumentList @("-S", "127.0.0.1:$port", "-t", $public) -PassThru -WindowStyle Hidden
    Start-Sleep -Milliseconds 800

    $handler = New-Object System.Net.Http.HttpClientHandler
    $handler.CookieContainer = New-Object System.Net.CookieContainer
    $client = New-Object System.Net.Http.HttpClient($handler)
    $base = "http://127.0.0.1:$port"

    $sessionResponse = $client.GetAsync("$base/api.php?path=me").GetAwaiter().GetResult()
    if (-not $sessionResponse.IsSuccessStatusCode) { throw "Could not initialize PHP session." }
    $sessionData = $sessionResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
    if (-not $sessionData.csrfToken) { throw "The API did not issue a CSRF token." }
    $client.DefaultRequestHeaders.Add("X-CSRF-Token", $sessionData.csrfToken)

    $basePayload = @{
        full_name = "Fareline Auth Validation"
        email = "auth-validation@example.invalid"
        phone = "01712345678"
    }

    $mismatchPayload = $basePayload + @{
        password = "CorrectHorse9!"
        confirm_password = "DifferentHorse9!"
    }
    $mismatchBody = ConvertTo-Json -InputObject $mismatchPayload -Compress
    $mismatchContent = New-Object System.Net.Http.StringContent($mismatchBody, [System.Text.Encoding]::UTF8, "application/json")
    $mismatchResponse = $client.PostAsync("$base/api.php?path=auth/register", $mismatchContent).GetAwaiter().GetResult()
    $mismatchText = $mismatchResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if ([int]$mismatchResponse.StatusCode -ne 422 -or $mismatchText -notmatch "password and confirmation do not match") {
        throw "Mismatched confirmation was not rejected as expected: HTTP $([int]$mismatchResponse.StatusCode) $mismatchText"
    }
    Write-Host "PASS  PHP API rejects mismatched confirmation (HTTP 422)" -ForegroundColor Green

    $shortPayload = @{
        full_name = "Fareline Auth Validation"
        email = "auth-short-password@example.invalid"
        phone = "01712345678"
        password = "Ab1!"
        confirm_password = "Ab1!"
    }
    $shortBody = ConvertTo-Json -InputObject $shortPayload -Compress
    $shortContent = New-Object System.Net.Http.StringContent($shortBody, [System.Text.Encoding]::UTF8, "application/json")
    $shortResponse = $client.PostAsync("$base/api.php?path=auth/register", $shortContent).GetAwaiter().GetResult()
    $shortText = $shortResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if ([int]$shortResponse.StatusCode -ne 422 -or $shortText -notmatch "between 8 and 64 characters") {
        throw "A password shorter than 8 characters was not rejected as expected: HTTP $([int]$shortResponse.StatusCode) $shortText"
    }
    Write-Host "PASS  PHP API rejects a short password (HTTP 422)" -ForegroundColor Green

    $weakPayload = $basePayload + @{
        password = "lowercase9"
        confirm_password = "lowercase9"
    }
    $weakBody = ConvertTo-Json -InputObject $weakPayload -Compress
    $weakContent = New-Object System.Net.Http.StringContent($weakBody, [System.Text.Encoding]::UTF8, "application/json")
    $weakResponse = $client.PostAsync("$base/api.php?path=auth/register", $weakContent).GetAwaiter().GetResult()
    $weakText = $weakResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if ([int]$weakResponse.StatusCode -ne 422 -or $weakText -notmatch "uppercase letter") {
        throw "A password without the required character mix was not rejected: HTTP $([int]$weakResponse.StatusCode) $weakText"
    }
    Write-Host "PASS  PHP API rejects a password without all four character classes (HTTP 422)" -ForegroundColor Green

    $badPhonePayload = $basePayload.Clone()
    $badPhonePayload.phone = "01234567890"
    $badPhonePayload.password = "CorrectHorse9!"
    $badPhonePayload.confirm_password = "CorrectHorse9!"
    $badPhoneBody = ConvertTo-Json -InputObject $badPhonePayload -Compress
    $badPhoneContent = New-Object System.Net.Http.StringContent($badPhoneBody, [System.Text.Encoding]::UTF8, "application/json")
    $badPhoneResponse = $client.PostAsync("$base/api.php?path=auth/register", $badPhoneContent).GetAwaiter().GetResult()
    $badPhoneText = $badPhoneResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if ([int]$badPhoneResponse.StatusCode -ne 422 -or $badPhoneText -notmatch "11-digit Bangladesh mobile number") {
        throw "An invalid Bangladesh mobile number was not rejected: HTTP $([int]$badPhoneResponse.StatusCode) $badPhoneText"
    }
    Write-Host "PASS  PHP API rejects an invalid Bangladesh mobile number (HTTP 422)" -ForegroundColor Green

    $missingPhonePayload = @{
        full_name = "Fareline Auth Validation"
        email = "auth-missing-phone@example.invalid"
        password = "CorrectHorse9!"
        confirm_password = "CorrectHorse9!"
    }
    $missingPhoneBody = ConvertTo-Json -InputObject $missingPhonePayload -Compress
    $missingPhoneContent = New-Object System.Net.Http.StringContent($missingPhoneBody, [System.Text.Encoding]::UTF8, "application/json")
    $missingPhoneResponse = $client.PostAsync("$base/api.php?path=auth/register", $missingPhoneContent).GetAwaiter().GetResult()
    $missingPhoneText = $missingPhoneResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if ([int]$missingPhoneResponse.StatusCode -ne 422 -or $missingPhoneText -notmatch "phone is required") {
        throw "A missing phone number was not rejected: HTTP $([int]$missingPhoneResponse.StatusCode) $missingPhoneText"
    }
    Write-Host "PASS  PHP API rejects a missing phone number (HTTP 422)" -ForegroundColor Green
    Write-Host "AUTH_API_TESTS=PASS" -ForegroundColor Green
}
finally {
    if ($client) { $client.Dispose() }
    if ($handler) { $handler.Dispose() }
    if ($server -and -not $server.HasExited) { Stop-Process -Id $server.Id -Force }
}
