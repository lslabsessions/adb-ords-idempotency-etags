param(
    # ORDS base URL for the application schema: https://<hostname>/ords/<schema-alias>
    # Example: https://adb.example.com/ords/app_dev
    [Parameter(Mandatory)] [string] $SchemaUrl,

    # CLIENT_ID of the OAuth2 client registered in ORDS
    # curl prompts separately for the client secret
    [Parameter(Mandatory)] [string] $ClientId,
    [int] $UserId = 3
)

$ErrorActionPreference = 'Stop'
$base = $SchemaUrl.TrimEnd('/')

# Obtain an OAuth2 access token using the CLIENT_ID and CLIENT_SECRET
# curl prompts for the CLIENT_SECRET
$tokenJson = curl.exe -fsS --user $ClientId --data 'grant_type=client_credentials' "$base/oauth/token"
if ($LASTEXITCODE -ne 0) { throw 'Token request failed.' }
$token = ($tokenJson | ConvertFrom-Json).access_token
if (-not $token) { throw 'No access token in the response.' }

$authorization = "Authorization: Bearer $token"
foreach ($path in "users/$UserId", "users/$UserId/hash") {
    $url = "$base/profile-lab/$path"
    Write-Host "GET /profile-lab/$path"
    $response = curl.exe -fsS -i --header $authorization $url
    if ($LASTEXITCODE -ne 0) { throw 'Initial GET failed.' }
    $response

    # Read the ETag from the response headers, keeping its quotation marks
    $etagHeader = $response -match '^ETag:'
    if (-not $etagHeader) { throw "Missing ETag for $path" }
    $etag = ($etagHeader | Select-Object -Last 1).Substring(5).Trim()

    # Repeat the GET with the ETag from this URL
    $conditionalHeader = "If-None-Match: $etag"
    Write-Host "GET /profile-lab/$path"
    Write-Host $conditionalHeader
    $conditionalHeader | curl.exe -sS -i --header $authorization --header '@-' $url
    if ($LASTEXITCODE -ne 0) { throw 'Conditional GET failed.' }
    Write-Host
}
