param(
    # ORDS base URL for the application schema: https://<hostname>/ords/<schema-alias>
    # Example: https://adb.example.com/ords/app_dev
    [Parameter(Mandatory)] [string] $SchemaUrl,

    # OAuth2 client ID of the OAuth2 client registered in ORDS
    # curl prompts separately for the client secret
    [Parameter(Mandatory)] [string] $ClientId
)

$ErrorActionPreference = 'Stop'
$base = $SchemaUrl.TrimEnd('/')

# Obtain an OAuth2 access token using the CLIENT_ID and CLIENT_SECRET
# curl prompts for the CLIENT_SECRET
$tokenJson = curl.exe -fsS --user $ClientId --data 'grant_type=client_credentials' "$base/oauth/token"
if ($LASTEXITCODE -ne 0) { throw 'Token request failed.' }
$token = ($tokenJson | ConvertFrom-Json).access_token
if (-not $token) { throw 'No access token in the response.' }

$body = '{"display_name":"Alex Silva","street_address":"10 Oak Street","postal_code":"1750-100"}'

# Send the same POST twice using the bearer token obtained above
# Omit Idempotency-Key from both requests. Without it, this endpoint cannot
# identify the second POST as a retry and creates a separate user for each request
foreach ($attempt in 1, 2) {
    Write-Host "POST $attempt (without Idempotency-Key)"
    $body | curl.exe -sS -i --header "Authorization: Bearer $token" --header 'Content-Type: application/json' --data-binary '@-' "$base/profile-lab/users"
    if ($LASTEXITCODE -ne 0) { throw 'POST request failed.' }
    Write-Host
}
