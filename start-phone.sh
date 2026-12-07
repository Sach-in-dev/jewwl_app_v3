#!/bin/bash
# Run the app on this Mac and open it on your phone through ngrok.
#   ./start-phone.sh          start with the existing build
#   ./start-phone.sh build    rebuild first (after code changes)
# Press Ctrl-C to stop.

cd "$(dirname "$0")" || exit 1

if [ "$1" = "build" ] || [ ! -f build/web/index.html ]; then
  echo "Building the app, this takes about 2 minutes..."
  flutter build web --release --dart-define=DEMO_LOGIN=true --no-tree-shake-icons --pwa-strategy=none || exit 1
fi

# Start the web server unless one is already running on port 8080.
if ! lsof -nP -iTCP:8080 -sTCP:LISTEN >/dev/null 2>&1; then
  python3 -m http.server 8080 --bind 127.0.0.1 --directory build/web >/dev/null 2>&1 &
  SERVER_PID=$!
  trap 'kill $SERVER_PID 2>/dev/null' EXIT
fi

# Open the https link shown next to "Forwarding" on your phone.
ngrok http 8080
