#!/data/data/com.termux/files/usr/bin/bash
# Helper wrapper to manage the OpenCode Mobile Termux server
# Usage: oc-ctl.sh {start|stop|restart|status|logs|doctor}

set -euo pipefail

BASE="$HOME/.local/share/opencode-mobile"
LAUNCHER="$HOME/bin/oc-app-server"
PASSWORD_FILE="$BASE/server-password"
LOG_FILE="$BASE/server.log"
SERVER_URL="${SERVER_URL:-http://127.0.0.1:4096}"
PROC_PATTERN='[o]pencode serve --hostname 127[.]0[.]0[.]1 --port 4096'

is_running() {
  pgrep -f "$PROC_PATTERN" >/dev/null 2>&1
}

cmd_start() {
  if [ ! -x "$LAUNCHER" ]; then
    echo "Error: launcher not found or not executable at $LAUNCHER" >&2
    exit 1
  fi
  if is_running; then
    echo "Server is already running."
    exit 0
  fi
  if command -v termux-wake-lock >/dev/null 2>&1; then
    termux-wake-lock
  fi
  mkdir -p "$BASE"
  nohup "$LAUNCHER" >> "$LOG_FILE" 2>&1 &
  echo "Server starting in background. Log: $LOG_FILE"
  echo "Run '$0 status' in a few seconds to verify."
}

cmd_stop() {
  if pkill -f "$PROC_PATTERN"; then
    echo "Stop signal sent; verify with '$0 status'."
  else
    echo "No matching server process found."
  fi
}

cmd_status() {
  if is_running; then
    echo "Process: RUNNING"
  else
    echo "Process: STOPPED"
  fi

  if [ -s "$PASSWORD_FILE" ]; then
    local http_code
    http_code=$(curl -sS --connect-timeout 3 --max-time 10 \
      --user "opencode:$(cat "$PASSWORD_FILE")" \
      -o /dev/null -w '%{http_code}' "$SERVER_URL/api/info" || echo "000")
    echo "API ($SERVER_URL/api/info): HTTP $http_code"
  else
    echo "API: skipped (missing $PASSWORD_FILE)"
  fi
}

cmd_logs() {
  if [ ! -f "$LOG_FILE" ]; then
    echo "No log file found at $LOG_FILE"
    exit 1
  fi
  tail -n "${1:-40}" "$LOG_FILE"
}

cmd_doctor() {
  echo "=== OpenCode Mobile Termux Doctor ==="
  echo "Launcher: $([ -x "$LAUNCHER" ] && echo "OK ($LAUNCHER)" || echo "MISSING")"
  echo "Password file: $([ -s "$PASSWORD_FILE" ] && echo "OK (present, not printed)" || echo "MISSING")"
  if command -v proot-distro >/dev/null 2>&1; then
    echo "proot-distro: OK"
  else
    echo "proot-distro: MISSING"
  fi
  cmd_status
  if [ -s "$PASSWORD_FILE" ]; then
    echo "--- /api/info response ---"
    curl -sS --connect-timeout 3 --max-time 10 \
      --user "opencode:$(cat "$PASSWORD_FILE")" \
      "$SERVER_URL/api/info" && echo "" || echo "(failed to reach $SERVER_URL/api/info)"
  fi
}

case "${1:-}" in
  start)   cmd_start ;;
  stop)    cmd_stop ;;
  restart) cmd_stop; sleep 2; cmd_start ;;
  status)  cmd_status ;;
  logs)    cmd_logs "${2:-40}" ;;
  doctor)  cmd_doctor ;;
  *)
    echo "Usage: $(basename "$0") {start|stop|restart|status|logs [N]|doctor}"
    exit 1
    ;;
esac
