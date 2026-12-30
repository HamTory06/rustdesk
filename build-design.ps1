# Requires the normal Windows Flutter runner build, matching generated bridge
# files and RustDesk's MSVC/vcpkg environment. Never install this portable UI.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    $runner = Join-Path $PSScriptRoot 'flutter\build\windows\x64\runner\Release'
    $out = Join-Path $PSScriptRoot 'build\RustDeskDesign'
    $target = Join-Path $PSScriptRoot 'target\design-client'
    if ($env:CARGO_TARGET_DIR) { $target = $env:CARGO_TARGET_DIR }
    if (!(Test-Path "$runner\rustdesk.exe")) { throw 'Build the Windows runner first.' }
    if (Get-Process RustDeskDesign -ErrorAction SilentlyContinue) {
        throw 'Close RustDeskDesign before rebuilding.'
    }
    cargo build --locked --release --lib --features design-client --target-dir $target
    if ($LASTEXITCODE) { throw 'Design core build failed.' }
    New-Item -ItemType Directory -Force -Path $out | Out-Null
    Copy-Item "$runner\rustdesk.exe" "$out\RustDeskDesign.exe" -Force
    Get-ChildItem $runner -File -Filter '*.dll' |
        Where-Object Name -ne 'librustdesk.dll' |
        Copy-Item -Destination $out -Force
    Copy-Item "$target\release\librustdesk.dll" $out -Force
    Copy-Item "$runner\data" $out -Recurse -Force
    Write-Output "$out\RustDeskDesign.exe"
} finally {
    Pop-Location
}
