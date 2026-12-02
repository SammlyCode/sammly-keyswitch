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
if ($LASTEXITCODE -ne 0) { throw 'Converter tests failed.' }
dotnet publish windows/Sammly.KeySwitch.csproj -c Release -r win-x64 --self-contained true -o dist/windows-x64
if ($LASTEXITCODE -ne 0) { throw 'Windows build failed.' }
$iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source
if (-not $iscc) { $iscc = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" }
if (-not (Test-Path $iscc)) { throw 'Install Inno Setup 6 from https://jrsoftware.org/isinfo.php, then run again.' }
& $iscc windows/setup.iss
if ($LASTEXITCODE -ne 0) { throw 'Installer build failed.' }
Get-FileHash dist/Sammly-KeySwitch-1-Windows-x64-Setup.exe -Algorithm SHA256
