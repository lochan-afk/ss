#!/usr/bin/env bash
# Drive the local target with noca-agent Lite mode (no model needed):
# run a terminal command, click into the xterm, type a command, screenshot.
set -euo pipefail

NOCA_DIR="${NOCA_DIR:-/home/user/nvidia/noca}"
STATE_DIR="${NOCA_LOCAL_STATE:-$HOME/.noca-local}"
CFG="${NOCA_AGENT_CONFIG:-$(cd "$(dirname "$0")/.." && pwd)/config/agent.local.toml}"

export NOCA_AGENT_SERVICES__AUTH_TOKEN="$(cat "$STATE_DIR/service-auth-token")"
agent() { "$NOCA_DIR/agent/.venv/bin/noca-agent" --config "$CFG" "$@"; }
field() { python3 -c "import json,sys;print(json.load(sys.stdin)$1)"; }
SESSION="demo-$(date +%s)"

agent lite-start --session-id "$SESSION" --force >/dev/null

echo "== terminal service"
agent lite-request --service terminal --method POST --path /command/execute \
  --json '{"command": "uname -a", "timeout": 30}' --timeout 60 | field '["data"]["body"]["output"]'

echo "== computer service: click into xterm, type, press Enter"
SID=$(agent lite-view | field '["data"]["state_id"]')
agent lite-request --service computer --method POST --path /actions --json \
  "{\"state_id\":\"$SID\",\"idempotency_key\":\"$SESSION-click\",\"deadline_ms\":30000,
    \"actions\":[{\"action\":\"click\",\"target\":{\"point\":{\"space\":\"capture_px\",\"x\":400,\"y\":300}},\"button\":\"left\",\"count\":1}]}" \
  | field '["ok"]'
SID=$(agent lite-view | field '["data"]["state_id"]')
agent lite-request --service computer --method POST --path /actions --json \
  "{\"state_id\":\"$SID\",\"idempotency_key\":\"$SESSION-type\",\"deadline_ms\":30000,
    \"actions\":[{\"action\":\"type_text\",\"target\":{\"focused\":true},\"text\":\"echo NOCA is driving this desktop\"},
                 {\"action\":\"key_press\",\"target\":{\"focused\":true},\"key\":\"enter\"}]}" \
  | field '["ok"]'
sleep 1
echo "== screenshot: $(agent lite-view | field '["data"]["path"]')"

agent lite-terminate --status succeeded >/dev/null
