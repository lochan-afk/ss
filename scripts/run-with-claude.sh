#!/usr/bin/env bash
# Run a NOCA agent task on the local virtual desktop, using Claude as the model.
# Needs ANTHROPIC_API_KEY in the environment.
# Usage: scripts/run-with-claude.sh "task for the agent" [task-id]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NOCA_DIR="${NOCA_DIR:-/home/user/nvidia/noca}"
NOCA="${NOCA_BIN:-$(dirname "$NOCA_DIR")/bin/noca}"
MODEL="${CLAUDE_MODEL:-claude-opus-4-8}"
QUERY="${1:-Describe what is on the desktop}"
TASK_ID="${2:-task-$(date +%s)}"

: "${ANTHROPIC_API_KEY:?Set ANTHROPIC_API_KEY (an Anthropic Console API key) first}"

# 1. Build/install if needed, then start the desktop and controllers.
[ -x "$NOCA" ] && [ -d "$NOCA_DIR/agent/.venv" ] || NOCA_DIR="$NOCA_DIR" "$ROOT/scripts/setup-noca.sh"
"$ROOT/scripts/start-local-target.sh" "$NOCA_DIR"

# 2. Router: Claude provider + the two routes the agent config uses.
"$NOCA" router provider create --name claude --type anthropic --from-existing >/dev/null 2>&1 || true
for alias in noca/planning noca/general; do
  "$NOCA" router route add --alias "$alias" --provider claude --model "$MODEL" --timeout 600 >/dev/null 2>&1 \
    || "$NOCA" router route update "$alias" --provider claude --model "$MODEL" --timeout 600 >/dev/null
done
# Restart so the router picks up the current key from this shell.
"$NOCA" router stop >/dev/null 2>&1 || true
"$NOCA" router start >/dev/null

# 3. Check Claude answers through the router before starting a task.
reply=$(curl -sS -m 60 http://127.0.0.1:8090/v1/chat/completions -H 'content-type: application/json' \
  -d '{"model":"noca/general","messages":[{"role":"user","content":"Reply with OK"}],"max_tokens":10}')
if ! grep -q '"choices"' <<<"$reply"; then
  echo "Claude request failed through the router: $reply" >&2
  exit 1
fi
echo "Claude ($MODEL) reachable through the router."

# 4. Run the task. --approve-tools lets it act without stopping for each approval.
export NOCA_AGENT_SERVICES__AUTH_TOKEN="$(cat "${NOCA_LOCAL_STATE:-$HOME/.noca-local}/service-auth-token")"
AGENT=("$NOCA_DIR/agent/.venv/bin/noca-agent" --config "$ROOT/config/agent.local.toml")
"${AGENT[@]}" run --task-id "$TASK_ID" --query "$QUERY" --mode sequential --approve-tools
echo
echo "Follow it with:"
echo "  ${AGENT[*]} status --task-id $TASK_ID"
echo "  ${AGENT[*]} events --task-id $TASK_ID --after 0"
