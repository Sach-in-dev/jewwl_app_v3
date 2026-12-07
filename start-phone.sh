#!/bin/bash
# Run the Varso web + sync API server on this Mac and expose it with ngrok.
#   ./start-phone.sh          start with the existing build
#   ./start-phone.sh build    rebuild first (after code changes)
# Press Ctrl-C to stop.

cd "$(dirname "$0")" || exit 1

if [ "$1" = "build" ] || [ ! -f build/web/index.html ]; then
  echo "Building the app, this takes about 2 minutes..."
  flutter build web --release --dart-define=DEMO_LOGIN=true --no-tree-shake-icons --pwa-strategy=none || exit 1
fi

# Start the sync + web server unless one with /api/health is already running on 8080.
if ! curl -sf http://127.0.0.1:8080/api/health >/dev/null 2>&1; then
  if lsof -nP -iTCP:8080 -sTCP:LISTEN >/dev/null 2>&1; then
    echo "Port 8080 is in use by another server. Stop it first so Varso sync API can run on 8080."
    exit 1
  fi
  python3 server/sync_server.py --host 127.0.0.1 --port 8080 --web-dir build/web --data-file data/varso_sync_data.json &
  SERVER_PID=$!
  trap 'kill $SERVER_PID 2>/dev/null' EXIT
  sleep 1
fi

echo ""
echo "=================================================================="
echo "Varso Sync Server is running on http://127.0.0.1:8080"
echo "Copy the https://... ngrok Forwarding URL below and paste it into"
echo "the Varso Android APK (Login -> PC Server, or Profile -> PC Sync)."
echo "=================================================================="
echo ""

ngrok http 8080
