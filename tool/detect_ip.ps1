# ===========================================================
#  tool/detect_ip.ps1
#  Detects the machine's LAN IP and writes .flutter-define.json
#  Called by run.ps1 AND by the VS Code pre-launch task.
# ===========================================================

$root = Split-Path $PSScriptRoot -Parent

# --- Detect LAN IP (prefer DHCP Wi-Fi/Ethernet, avoid virtual adapters) ---
$ip = Get-NetIPAddress -AddressFamily IPv4 |
      Where-Object {
          $_.PrefixOrigin -eq 'Dhcp' -and
          $_.IPAddress    -notlike '169.*'
      } |
      Sort-Object {
          (Get-NetIPInterface -InterfaceIndex $_.InterfaceIndex -ErrorAction SilentlyContinue).InterfaceMetric
      } |
      Select-Object -First 1 -ExpandProperty IPAddress

if (-not $ip) {
    $ip = Get-NetIPAddress -AddressFamily IPv4 |
          Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.*' -and $_.IPAddress -notlike '172.*' } |
          Select-Object -First 1 -ExpandProperty IPAddress
}

if (-not $ip) {
    Write-Host "WARNING: Could not detect a LAN IP -- falling back to 10.0.2.2 (emulator)" -ForegroundColor Yellow
    $ip = "10.0.2.2"
}

# Backend traffic goes through the Nginx API gateway over HTTPS (:443); Keycloak stays direct.
$keycloakUrl    = "http://${ip}:8080"
$backendUrl     = "https://${ip}/api/core"
$djangoUrl      = "https://${ip}/api/monitoring"
$storytellerUrl = "https://${ip}/api/storyteller"

# --- Write .flutter-define.json (read by flutter --dart-define-from-file) ---
$json = @{
    KEYCLOAK_BASE_URL    = $keycloakUrl
    BACKEND_BASE_URL     = $backendUrl
    DJANGO_BASE_URL      = $djangoUrl
    STORYTELLER_BASE_URL = $storytellerUrl
} | ConvertTo-Json

$outFile = Join-Path $root ".flutter-define.json"
$json | Set-Content -Path $outFile -Encoding UTF8

Write-Host "OK  IP detected  : $ip"          -ForegroundColor Cyan
Write-Host "OK  Keycloak URL    : $keycloakUrl"    -ForegroundColor Green
Write-Host "OK  Backend URL     : $backendUrl"     -ForegroundColor Green
Write-Host "OK  Django URL      : $djangoUrl"      -ForegroundColor Green
Write-Host "OK  Storyteller URL : $storytellerUrl" -ForegroundColor Green
Write-Host "OK  Written to   : .flutter-define.json" -ForegroundColor DarkGray

exit 0
