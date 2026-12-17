# Build a single-threaded Web pack and companion manifest from Windows.
param([string]$Godot = $env:GODOT)
$ErrorActionPreference = 'Stop'
if (-not $Godot) { $Godot = 'godot' }
function Invoke-GameEngine([string[]]$Arguments) {
    & $Godot --headless --path . @Arguments 2>&1 | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "Godot failed ($LASTEXITCODE) running $Arguments" }
}
Push-Location (Split-Path $PSScriptRoot)
try {
    $manifest = Get-Content -Raw manifest.json | ConvertFrom-Json
    if ($manifest.id -cnotmatch '^[a-z0-9]+(-[a-z0-9]+)*$') { throw 'Invalid game id' }
    $pack = "build/$($manifest.id).pck"
    New-Item build -ItemType Directory -Force | Out-Null
    Invoke-GameEngine @('--import')
    Invoke-GameEngine @('--editor', '--quit')
    Invoke-GameEngine @('-s', 'tests/RunTests.gd')
    Invoke-GameEngine @('-s', 'tools/check_budgets.gd')
    Invoke-GameEngine @('--export-pack', 'Web', $pack)
    $manifest.sizeBytes = (Get-Item -LiteralPath $pack).Length
    if ($manifest.sizeBytes -le 0 -or $manifest.sizeBytes -gt 15728640) { throw 'Pack is empty or exceeds 15 MiB' }
    $manifest.sha256 = (Get-FileHash -LiteralPath $pack -Algorithm SHA256).Hash.ToLowerInvariant()
    $manifest | ConvertTo-Json -Depth 20 | Set-Content build/manifest.json -Encoding utf8NoBOM
    Write-Output "Exported $pack ($($manifest.sizeBytes) bytes), sha256 $($manifest.sha256)"
} finally {
    Pop-Location
}
