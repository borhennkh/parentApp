#!/usr/bin/env bash
# ===========================================================
#  tool/detect_ip.sh
#  Detects the machine's LAN IP and writes .flutter-define.json
#  Called by run.sh AND by the VS Code pre-launch task.
# ===========================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$SCRIPT_DIR")"

# macOS: try en0 (Wi-Fi) then en1 (Ethernet)
if command -v ipconfig &>/dev/null; then
    IP=$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || true)
fi

# Linux fallback
if [ -z "$IP" ] && command -v hostname &>/dev/null; then
    IP=$(hostname -I 2>/dev/null | awk '{print $1}')
fi

if [ -z "$IP" ]; then
    echo "⚠  Could not detect a LAN IP — falling back to 10.0.2.2 (emulator)"
    IP="10.0.2.2"
fi

# Backend traffic goes through the Nginx API gateway over HTTPS (:443); Keycloak stays direct.
KEYCLOAK_URL="http://${IP}:8080"
BACKEND_URL="https://${IP}/api/core"
DJANGO_URL="https://${IP}/api/monitoring"
STORYTELLER_URL="https://${IP}/api/storyteller"

cat > "${ROOT}/.flutter-define.json" <<EOF
{
  "KEYCLOAK_BASE_URL":    "${KEYCLOAK_URL}",
  "BACKEND_BASE_URL":     "${BACKEND_URL}",
  "DJANGO_BASE_URL":      "${DJANGO_URL}",
  "STORYTELLER_BASE_URL": "${STORYTELLER_URL}"
}
EOF

echo "✔  IP detected     : $IP"
echo "✔  Keycloak URL    : $KEYCLOAK_URL"
echo "✔  Backend URL     : $BACKEND_URL"
echo "✔  Django URL      : $DJANGO_URL"
echo "✔  Storyteller URL : $STORYTELLER_URL"
echo "✔  Written to      : .flutter-define.json"
