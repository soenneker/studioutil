param([Parameter(Mandatory)][string]$Payload)

$ErrorActionPreference = 'Stop'
if (!$env:ACTIONS_ID_TOKEN_REQUEST_URL -or !$env:ACTIONS_ID_TOKEN_REQUEST_TOKEN) {
    throw 'Marketplace publishing requires GitHub Actions OIDC.'
}

# The 18.13 publisher reports VS30063 after authenticating. Keep the build on the runner SDK.
$version = '18.12.1606'
$hash = 'E0E10656AE1C838D82E1ED68B71C880FB7B9F314698607E581E355A0772EAA6E'
$work = Join-Path $env:RUNNER_TEMP 'marketplace'
New-Item -ItemType Directory -Path $work | Out-Null
$archive = Join-Path $work 'tools.zip'
Invoke-WebRequest "https://api.nuget.org/v3-flatcontainer/microsoft.vssdk.buildtools/$version/microsoft.vssdk.buildtools.$version.nupkg" -OutFile $archive
if ((Get-FileHash $archive -Algorithm SHA256).Hash -ne $hash) {
    throw 'Unexpected Microsoft.VSSDK.BuildTools package hash.'
}
Expand-Archive $archive -DestinationPath "$work/sdk"
$publisher = & "$PSScriptRoot/Initialize-VsixPublisher.ps1" -Publisher "$work/sdk/tools/VSSDK/bin/VsixPublisher.exe" -OutputDirectory "$work/publisher"

# Use the current Marketplace exchange protocol. The 18.12 -oidc switch uses the older Bearer scheme.
$manifest = Get-Content -Raw vs-publish.json | ConvertFrom-Json
$oidc = Invoke-RestMethod "$env:ACTIONS_ID_TOKEN_REQUEST_URL&audience=marketplace.visualstudio.com" `
    -Headers @{ Authorization = "Bearer $env:ACTIONS_ID_TOKEN_REQUEST_TOKEN" } -MaximumRedirection 0
if (!$oidc.value) { throw 'GitHub did not issue an OIDC token.' }
Write-Host "::add-mask::$($oidc.value)"
$session = Invoke-RestMethod 'https://marketplace.visualstudio.com/_apis/gallery/token?api-version=7.2-preview.1' `
    -Method Post -Headers @{ Authorization = "FederatedToken $($oidc.value)" } -MaximumRedirection 0 `
    -ContentType 'application/json' -Body (@{ publisherName = $manifest.publisher } | ConvertTo-Json)
if (!$session.credential) { throw 'Marketplace did not issue a session credential.' }
Write-Host "::add-mask::$($session.credential)"
Write-Host "Marketplace accepted GitHub OIDC for $($manifest.publisher)."

& $publisher publish -payload $Payload -publishManifest vs-publish.json -personalAccessToken $session.credential
if ($LASTEXITCODE) { throw "VsixPublisher exited with code $LASTEXITCODE." }
