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

$queryPath = "/profile-lab/users/$UserId"
$auth = "Authorization: Bearer $token"

function Get-LabProfile([string] $Path, [string] $ExpectedStatus, [string] $PreviousETag) {
    Write-Host "GET $Path"
    $headers = @()
    if ($PreviousETag) {
        $header = "If-None-Match: $PreviousETag"
        Write-Host $header
        [IO.File]::WriteAllText($headerFile, $header)
        $headers = @('--header', "@$headerFile")
    }
    $response = @(curl.exe -sS -i --header $auth @headers "$base$Path")
    if ($LASTEXITCODE -ne 0) { throw 'GET transfer failed.' }
    $response | ForEach-Object { Write-Host $_ }
    if ($response[0] -notmatch "^HTTP/\S+ $ExpectedStatus\b") { throw "Expected HTTP $ExpectedStatus for $Path." }
    $etag = $response -match '^ETag:' | Select-Object -First 1
    if (-not $etag) { throw "Missing ETag for $Path." }
    return $etag.Substring(5).Trim()
}

$headerFile = [IO.Path]::GetTempFileName()
try {
    $queryETag = Get-LabProfile $queryPath '200'
    $hashETag = Get-LabProfile "$queryPath/hash" '200'

    # Skip profile_version deliberately. A commit makes the edit visible to ORDS
    Write-Host @"
Run in APP_DEV:
update lab_users
   set street_address = case street_address when '42 Cedar Road' then '18 Birch Lane' else '42 Cedar Road' end
 where user_id = $UserId;
commit;
"@
    [void](Read-Host 'After committing the address change, press Enter')

    $null = Get-LabProfile $queryPath '304' $queryETag
    $newHash = Get-LabProfile "$queryPath/hash" '200' $hashETag
    if ($newHash -ceq $hashETag) { throw 'Expected a new HASH ETag for the changed JSON.' }
} finally {
    Remove-Item -LiteralPath $headerFile
}

