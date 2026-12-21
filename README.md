# Running NVIDIA NOCA locally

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

## Model-driven tasks

`run` tasks need an OpenAI-compatible model endpoint that supports tool calls and screenshots.
Edit `config/agent.local.toml` (`model`, `base_url`), then:

```bash
export NOCA_AGENT_MODELS__DEFAULT__API_KEY=...   # e.g. an NVIDIA API catalog key
export NOCA_AGENT_SERVICES__AUTH_TOKEN="$(cat ~/.noca-local/service-auth-token)"
A="/home/user/nvidia/noca/agent/.venv/bin/noca-agent --config config/agent.local.toml"
$A config --check
$A run --task-id demo --query "Describe what is on the desktop" --mode sequential
$A events --task-id demo --after 0
```

## What does not work here

- `noca vm create` needs Multipass and KVM.
- `noca sandbox ...` and `noca gateway ...` need a Docker daemon and OpenShell.

Use a regular Linux or macOS machine with the official
[quickstart](https://github.com/NVIDIA/NOCA/blob/main/hosted_docs/docs/quickstart/index.mdx) for those.
