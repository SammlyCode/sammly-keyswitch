param(
    [ValidateSet('win-x64', 'win-arm64', 'all')]
    [string]$Runtime = 'win-x64'
)

$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

foreach ($line in Get-Content assets/brand/SHA256SUMS) {
    if ($line -notmatch '^([a-f0-9]{64})  (.+)$') { throw 'Invalid branding checksum record.' }
    $expected = $Matches[1]; $relative = $Matches[2]
    $actual = (Get-FileHash (Join-Path 'assets' $relative) -Algorithm SHA256).Hash
    if ($actual -ne $expected) { throw "Original branding checksum mismatch: $relative" }
}

if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { throw 'Install the .NET 10 SDK first.' }

dotnet run --project tests/ConverterTests.csproj -c Release
if ($LASTEXITCODE -ne 0) { throw 'Converter and AutoCorrection tests failed.' }

$iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source
if (-not $iscc) { $iscc = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" }
if (-not (Test-Path $iscc)) { throw 'Install Inno Setup 6 from https://jrsoftware.org/isinfo.php, then run again.' }

$targets = if ($Runtime -eq 'all') { @('win-x64', 'win-arm64') } else { @($Runtime) }

foreach ($rid in $targets) {
    $outDir = "dist/$rid" -replace '^dist/win-', 'dist/windows-'
    dotnet publish windows/Sammly.KeySwitch.csproj -c Release -r $rid --self-contained true -o $outDir
    if ($LASTEXITCODE -ne 0) { throw "Windows build failed for $rid." }

    $archLabel = if ($rid -eq 'win-x64') { 'x64' } else { 'arm64' }
    $portableZip = "dist/Sammly-KeySwitch-1-Windows-$archLabel-Portable.zip"
    if (Test-Path $portableZip) { Remove-Item $portableZip -Force }
    Compress-Archive -Path "$outDir/*" -DestinationPath $portableZip

    $iss = if ($rid -eq 'win-x64') { 'windows/setup.iss' } else { 'windows/setup-arm64.iss' }
    & $iscc $iss
    if ($LASTEXITCODE -ne 0) { throw "Installer build failed for $rid." }

    $setupExe = "dist/Sammly-KeySwitch-1-Windows-$archLabel-Setup.exe"
    $hashExe = (Get-FileHash $setupExe -Algorithm SHA256).Hash.ToLowerInvariant()
    "$hashExe  $(Split-Path $setupExe -Leaf)" | Set-Content "$setupExe.sha256"
    $hashZip = (Get-FileHash $portableZip -Algorithm SHA256).Hash.ToLowerInvariant()
    "$hashZip  $(Split-Path $portableZip -Leaf)" | Set-Content "$portableZip.sha256"
    Write-Host "Built $setupExe ($hashExe)"
    Write-Host "Built $portableZip ($hashZip)"
}
