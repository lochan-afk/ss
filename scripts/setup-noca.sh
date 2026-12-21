#!/usr/bin/env bash
# Clone NVIDIA/NOCA and build/install everything needed to run it locally
# on a Linux host without KVM/Multipass: Go CLI, Python agent, controllers,
# and the X11 tools for a virtual desktop.
set -euo pipefail

NOCA_DIR="${NOCA_DIR:-/home/user/nvidia/noca}"
BIN_DIR="${BIN_DIR:-$(dirname "$NOCA_DIR")/bin}"

if [ ! -d "$NOCA_DIR/.git" ]; then
  mkdir -p "$(dirname "$NOCA_DIR")"
  GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/NVIDIA/NOCA "$NOCA_DIR"
fi

# System packages for the virtual desktop (Xvfb + window manager + terminal).
if command -v apt-get >/dev/null; then
  SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO=sudo
  $SUDO apt-get update -qq
  DEBIAN_FRONTEND=noninteractive $SUDO apt-get install -y -qq \
    xvfb xauth x11-utils openbox xterm xdotool wmctrl python3-tk openssl
fi

# Go CLI (`noca`).
mkdir -p "$BIN_DIR"
(cd "$NOCA_DIR" && go build -o "$BIN_DIR/noca" .)
echo "built $BIN_DIR/noca"

# Python agent (`noca-agent`), with test extras.
(cd "$NOCA_DIR/agent" && uv sync --locked --extra test)

# Controllers (computer / browser / terminal services).
(cd "$NOCA_DIR/controllers" && uv venv --allow-existing --python 3.12 .venv \
  && VIRTUAL_ENV=.venv uv pip install -r requirements.txt)

echo "done. next: scripts/start-local-target.sh \"$NOCA_DIR\""
