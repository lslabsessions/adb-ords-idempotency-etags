param(
    # ORDS base URL for the application schema: https://<hostname>/ords/<schema-alias>
    # Example: https://adb.example.com/ords/app_dev
    [Parameter(Mandatory)] [string] $SchemaUrl,

    # CLIENT_ID of the OAuth2 client registered in ORDS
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

# Generate one key for this operation and reuse it for all three requests.
$key = [guid]::NewGuid().ToString()
$keyHeader = "Idempotency-Key: $key"

foreach ($attempt in 1, 2, 3) {
    if ($attempt -eq 3) {
        # Reuse the key with a different postal code to demonstrate HTTP 422
        $body = $body.Replace('1750-100', '1750-200')
    }

    # Show the same key header passed to curl; keep the bearer token private
    Write-Host "POST $attempt /profile-lab/users"
    Write-Host $keyHeader
    Write-Host $body
    $body | curl.exe -sS -i --header "Authorization: Bearer $token" --header $keyHeader --header 'Content-Type: application/json' --data-binary '@-' "$base/profile-lab/users"
    if ($LASTEXITCODE -ne 0) { throw 'POST request failed.' }
    Write-Host
}
