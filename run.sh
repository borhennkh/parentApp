#!/usr/bin/env bash
# ============================================================
#  run.sh — Auto-detect LAN IP and launch Flutter  (Mac / Linux)
#  Usage:  ./run.sh
#          ./run.sh --device-id chrome
#          ./run.sh --release
# ============================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo ""
echo "=== Detecting LAN IP ==="

# Generate .flutter-define.json
bash "${SCRIPT_DIR}/tool/detect_ip.sh"

echo ""

flutter run \
    --dart-define-from-file="${SCRIPT_DIR}/.flutter-define.json" \
    "$@"
