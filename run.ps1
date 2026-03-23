# ============================================================
#  run.ps1 — Auto-detect LAN IP and launch Flutter
#  Usage:  .\run.ps1
#          .\run.ps1 -Device chrome        (target a specific device)
#          .\run.ps1 -Release              (release mode)
# ============================================================
param(
    [string]$Device  = "",
    [switch]$Release
)

Write-Host ""
Write-Host "=== Detecting LAN IP ==="  -ForegroundColor DarkGray

# --- Generate .flutter-define.json with the current LAN IP -----------------
& "$PSScriptRoot\tool\detect_ip.ps1"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ""

# --- Build the flutter run command -----------------------------------------
$flutterArgs = @(
    "run",
    "--dart-define-from-file=.flutter-define.json"
)

if ($Device)  { $flutterArgs += "--device-id=$Device" }
if ($Release) { $flutterArgs += "--release" }

Write-Host "Running: flutter $($flutterArgs -join ' ')" -ForegroundColor DarkGray
Write-Host ""

flutter @flutterArgs
