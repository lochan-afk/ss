#!/usr/bin/env bash
# Start a local NOCA "target machine" inside this Linux container:
#   - Xvfb virtual display + openbox window manager + an xterm
#   - self-signed TLS cert and bearer token for the controllers
#   - computer (8000), browser (8001) and terminal (8002) controllers
# Usage: scripts/start-local-target.sh [path/to/NOCA checkout]
set -euo pipefail

NOCA_DIR="${1:-${NOCA_DIR:-/home/user/nvidia/noca}}"
STATE_DIR="${NOCA_LOCAL_STATE:-$HOME/.noca-local}"
CTRL="$NOCA_DIR/controllers"
PY="$CTRL/.venv/bin/python"
export DISPLAY="${DISPLAY_NUM:-:1}"

mkdir -p "$STATE_DIR/logs"
chmod 700 "$STATE_DIR"

# --- credentials -----------------------------------------------------------
if [ ! -f "$STATE_DIR/server-cert.pem" ]; then
  (
    umask 077
    openssl req -x509 -newkey rsa:3072 -noenc -sha256 -days 30 \
      -keyout "$STATE_DIR/server-key.pem" -out "$STATE_DIR/server-cert.pem" \
      -subj '/CN=localhost' \
      -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1' \
      -addext 'basicConstraints=critical,CA:FALSE' \
      -addext 'extendedKeyUsage=serverAuth' 2>/dev/null
    python3 -c 'import secrets;print(secrets.token_urlsafe(32))' > "$STATE_DIR/service-auth-token"
  )
fi
export NOCA_SERVICE_AUTH_TOKEN_FILE="$STATE_DIR/service-auth-token"
export NOCA_SERVICE_TLS_CERT_FILE="$STATE_DIR/server-cert.pem"
export NOCA_SERVICE_TLS_KEY_FILE="$STATE_DIR/server-key.pem"
export NOCA_SERVICE_TLS_CA_FILE="$STATE_DIR/server-cert.pem"
export NOCA_SERVICE_AUTH_PUBLIC_DOCS=false

# --- virtual desktop -------------------------------------------------------
export XAUTHORITY="$STATE_DIR/Xauthority"
touch "$XAUTHORITY"
if ! xdpyinfo >/dev/null 2>&1; then
  xauth -f "$XAUTHORITY" add "$DISPLAY" . "$(mcookie)"
  nohup Xvfb "$DISPLAY" -screen 0 1920x1080x24 -auth "$XAUTHORITY" >"$STATE_DIR/logs/xvfb.log" 2>&1 </dev/null &
  for _ in $(seq 50); do xdpyinfo >/dev/null 2>&1 && break; sleep 0.2; done
  nohup openbox >"$STATE_DIR/logs/openbox.log" 2>&1 &
  for _ in $(seq 25); do wmctrl -m >/dev/null 2>&1 && break; sleep 0.2; done
  nohup xterm -geometry 120x40+50+50 >"$STATE_DIR/logs/xterm.log" 2>&1 &
fi

# --- controllers -----------------------------------------------------------
CHROME="$(ls -d /opt/pw-browsers/chromium-*/chrome-linux*/chrome 2>/dev/null | head -1 || true)"
listening() { (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }
start() { # name port cwd cmd...
  local name=$1 port=$2 cwd=$3; shift 3
  if listening "$port"; then echo "$name already on :$port"; return; fi
  (cd "$cwd" && PYTHONPATH="$CTRL" exec nohup "$@") </dev/null >"$STATE_DIR/logs/$name.log" 2>&1 &
  echo "started $name on :$port (log: $STATE_DIR/logs/$name.log)"
}
start computer 8000 "$CTRL" env COMPUTER_INTERACTION_PORT=8000 "$PY" -m computer_controller.run_server
start browser  8001 "$CTRL/browser_controller" env BROWSER_EXECUTABLE_PATH="$CHROME" "$PY" launcher.py
start terminal 8002 "$CTRL/terminal_controller" env TERMINAL_USE_RELOAD=false "$PY" run_server.py

for port in 8000 8001 8002; do
  for _ in $(seq 60); do listening "$port" && break; sleep 0.5; done
  listening "$port" && echo ":$port up" || echo ":$port NOT up (see logs)"
done
echo "state dir: $STATE_DIR"
