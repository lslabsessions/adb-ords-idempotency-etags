param(
    # ORDS base URL for the application schema, e.g. https://adb.example.com/ords/app_dev
    [Parameter(Mandatory)] [string] $SchemaUrl,
    # CLIENT_ID of the OAuth2 client registered in ORDS
    [Parameter(Mandatory)] [string] $ClientId,
    [int] $UserId = 3
)

$ErrorActionPreference = 'Stop'
$base = $SchemaUrl.TrimEnd('/')

# Obtain an OAuth2 token using the CLIENT_ID and the CLIENT_SECRET entered at the prompt
$tokenJson = curl.exe -fsS --user $ClientId --data 'grant_type=client_credentials' "$base/oauth/token"
if ($LASTEXITCODE -ne 0) { throw 'Token request failed.' }
$token = ($tokenJson | ConvertFrom-Json).access_token
if (-not $token) { throw 'No access token in the response.' }

# Use the bearer token for both GET requests and display the headers and body
foreach ($mode in 'none', 'default') {
    $path = "/profile-lab/users/$UserId/$mode"
    Write-Host "GET $path"
    $response = curl.exe -sS --fail-with-body -i --header "Authorization: Bearer $token" "$base$path"
    $response
    if ($LASTEXITCODE -ne 0) { throw "GET failed for $path" }
    $etag = $response -match '^ETag:'
    if ($mode -eq 'none' -and $etag) { throw 'Unexpected ETag for NONE.' }
    if ($mode -eq 'default' -and -not $etag) { throw 'Missing ETag for the default template.' }
    Write-Host
}
