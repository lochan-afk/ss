# Running NVIDIA NOCA locally

**On a Mac? Follow [MAC.md](MAC.md).**

Scripts to build and run [NVIDIA/NOCA](https://github.com/NVIDIA/NOCA) on a Linux host
that has **no KVM/Multipass and no Docker daemon**, for example a cloud dev container.

NOCA's normal quickstart runs the agent in an OpenShell sandbox and controls a Multipass
Ubuntu VM. Here the "target machine" is the same host instead:

- Xvfb display `:1` with openbox and an xterm
- the computer (8000), browser (8001) and terminal (8002) controllers, using a self-signed TLS cert
- `noca-agent` pointed at `localhost`

## Steps

```bash
scripts/setup-noca.sh            # clone NOCA, build `noca` CLI, install agent + controllers
scripts/start-local-target.sh    # virtual desktop + 3 controllers (state in ~/.noca-local)
scripts/lite-demo.sh             # agent drives the desktop/terminal with no model (Lite mode)
```

Requirements: Go, `uv`, git and apt. The scripts default to `/home/user/nvidia/noca`; set
`NOCA_DIR` to use another path. Chromium is taken from `/opt/pw-browsers` if present.

## Model-driven tasks with Claude

Shortcut: with `ANTHROPIC_API_KEY` set, `scripts/run-with-claude.sh "your task"` does all of the steps below.

The agent sends OpenAI-style chat requests to the local NOCA router, which converts
them to Claude's Messages API. `config/agent.local.toml` is already set up for this.

```bash
export ANTHROPIC_API_KEY=...        # Anthropic Console API key
N=/home/user/nvidia/bin/noca
$N router provider create --name claude --type anthropic --from-existing
$N router route add --alias noca/planning --provider claude --model claude-opus-4-8 --timeout 600
$N router route add --alias noca/general  --provider claude --model claude-opus-4-8 --timeout 600
$N router start

export NOCA_AGENT_SERVICES__AUTH_TOKEN="$(cat ~/.noca-local/service-auth-token)"
A="/home/user/nvidia/noca/agent/.venv/bin/noca-agent --config config/agent.local.toml"
$A run --task-id demo --query "Describe what is on the desktop" --mode sequential --approve-tools
$A events --task-id demo --after 0
```

Use `claude-opus-4-8`: the agent forces tool calls, which Claude Opus 5.5, Sonnet 5.5 and
Fable reject with a 400.

## What does not work here

- `noca vm create` needs Multipass and KVM.
- `noca sandbox ...` and `noca gateway ...` need a Docker daemon and OpenShell.

Use a regular Linux or macOS machine with the official
[quickstart](https://github.com/NVIDIA/NOCA/blob/main/hosted_docs/docs/quickstart/index.mdx) for those.
