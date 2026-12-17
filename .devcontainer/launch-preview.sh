#!/usr/bin/env bash
# Do not block Codespaces lifecycle while downloading or serving the preview.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .browser-build
pidfile=.browser-build/server.pid
if [[ -s "$pidfile" ]] && kill -0 "$(cat "$pidfile")" 2>/dev/null; then
    echo "ThreeAges preview launcher is already running."
    exit 0
fi
if curl --silent --fail --max-time 2 http://127.0.0.1:8000/index.html >/dev/null 2>&1; then
    echo "ThreeAges preview already serves port 8000."
    exit 0
fi
nohup bash browser/start.sh > .browser-build/server.log 2>&1 < /dev/null &
echo "$!" > "$pidfile"
echo "Preview launcher started in background. Log: .browser-build/server.log"
if [[ -n "${CODESPACE_NAME:-}" && -n "${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-}" ]]; then
    echo "Private browser URL (once server is running): https://${CODESPACE_NAME}-8000.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN}/"
fi
