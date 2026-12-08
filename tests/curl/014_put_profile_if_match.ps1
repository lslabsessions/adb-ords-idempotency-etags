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

$path = "/profile-lab/users/$UserId"
$url = "$base$path"
$auth = "Authorization: Bearer $token"

function Get-Profile {
    Write-Host "GET $path"
    $response = curl.exe -sS --fail-with-body -i --header $auth $url
    if ($LASTEXITCODE -ne 0) { throw ($response -join "`n") }
    $etagLine = $response -match '^ETag:' | Select-Object -Last 1
    if (-not $etagLine) { throw 'Missing ETag on GET.' }
    $etag = $etagLine.Substring(5).Trim()
    $json = $response[([array]::IndexOf($response, '') + 1)..($response.Length - 1)] -join "`n"
    Write-Host $response[0]
    Write-Host $etagLine
    Write-Host $json
    return @{ ETag = $etag; Profile = ($json | ConvertFrom-Json) }
}

# Use the initial ETag for both PUTs. The second edit should receive HTTP 412
$initial = Get-Profile
$profile = $initial.Profile
$ifMatch = "If-Match: $($initial.ETag)"
$firstAddress = '20 Maple Street'
if ($profile.street_address -eq $firstAddress) { $firstAddress = '10 Oak Street' }

# Store the If-Match header in a temporary file, preserving the ETag quotes without a trailing newline.
# For each PUT, curl reads that header and the JSON body from separate temporary files.
$file = [IO.Path]::GetTempFileName()
try {
    $headerFile = [IO.Path]::GetTempFileName()
    [IO.File]::WriteAllText($headerFile, $ifMatch)
    foreach ($address in $firstAddress, '30 Elm Street') {
        $body = [ordered]@{
            display_name   = $profile.display_name
            street_address = $address
            postal_code    = $profile.postal_code
        } | ConvertTo-Json -Compress
        [IO.File]::WriteAllText($file, $body)
        Write-Host "PUT $path"
        Write-Host $ifMatch
        Write-Host $body
        $result = curl.exe -sS --request PUT --header $auth --header "@$headerFile" --header 'Content-Type: text/plain' --data-binary "@$file" --write-out '\n%{http_code}' $url
        if ($LASTEXITCODE -ne 0) { throw 'PUT transfer failed.' }
        $code = @($result)[-1]
        Write-Host "HTTP $code"
        if ($address -eq $firstAddress -and $code -ne '204') { throw ($result -join "`n") }
    }
} finally {
    if ($headerFile) { Remove-Item -LiteralPath $headerFile }
    Remove-Item -LiteralPath $file
}

# Read back the stored address even if the second PUT was unexpectedly accepted
$final = Get-Profile
if ($code -ne '412') { throw "Expected 412 on the second PUT, received $code." }
if ($final.Profile.street_address -ne $firstAddress) { throw 'The first address was overwritten.' }
if ($final.ETag -eq $initial.ETag) { throw 'The profile ETag did not change.' }
