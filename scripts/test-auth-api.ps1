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
        password = "CorrectHorse9"
        confirm_password = "DifferentHorse9"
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
        password = "short123"
        confirm_password = "short123"
    }
    $shortBody = ConvertTo-Json -InputObject $shortPayload -Compress
    $shortContent = New-Object System.Net.Http.StringContent($shortBody, [System.Text.Encoding]::UTF8, "application/json")
    $shortResponse = $client.PostAsync("$base/api.php?path=auth/register", $shortContent).GetAwaiter().GetResult()
    $shortText = $shortResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if ([int]$shortResponse.StatusCode -ne 422 -or $shortText -notmatch "between 10 and 200 characters") {
        throw "A password shorter than 10 characters was not rejected as expected: HTTP $([int]$shortResponse.StatusCode) $shortText"
    }
    Write-Host "PASS  PHP API rejects a short password (HTTP 422)" -ForegroundColor Green
    Write-Host "AUTH_API_TESTS=PASS" -ForegroundColor Green
}
finally {
    if ($client) { $client.Dispose() }
    if ($handler) { $handler.Dispose() }
    if ($server -and -not $server.HasExited) { Stop-Process -Id $server.Id -Force }
}
