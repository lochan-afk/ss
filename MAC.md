# NOCA on your Mac, with Claude

This follows NVIDIA's official quickstart, using Claude as the model. The agent runs in a
sandbox on your Mac and controls an **Ubuntu desktop in a virtual machine**, not your own
macOS desktop, so it can't touch your files or apps.

You need: an **Apple silicon** Mac (M1 or newer), [Homebrew](https://brew.sh), and an
Anthropic Console API key (platform.claude.com → API Keys; it starts with `sk-ant-api`).

Paste each block into **Terminal**, one at a time, in the same window. Expect it to take
about 20–30 minutes, mostly downloads.

## 1. Install the tools

```bash
bash
brew install docker colima cosign
brew install --cask multipass
colima start
export DOCKER_HOST="unix://$HOME/.colima/default/docker.sock"
```

Check: `docker info` shows `OSType: linux`, `multipass list` works, `cosign version` prints a version.

## 2. Install NOCA and start the gateway

```bash
NOCA_TAG=v0.0.1
curl -fsSL "https://github.com/NVIDIA/NOCA/releases/download/$NOCA_TAG/install.sh" | NOCA_INSTALL_VERSION="$NOCA_TAG" sh
export PATH="$HOME/.local/bin:$PATH"
noca version
noca gateway start
noca gateway status
```

Wait until the gateway status shows `connected`.

## 3. Connect Claude

This asks for your key without showing it on screen:

```bash
read -r -s -p 'Anthropic API key: ' ANTHROPIC_API_KEY; echo
export ANTHROPIC_API_KEY
```

```bash
noca router provider create --name claude --type anthropic --from-existing
noca router route add --alias noca/planning --provider claude --model claude-opus-4-8 --timeout 600
noca router route add --alias noca/general  --provider claude --model claude-opus-4-8 --timeout 600
noca router start
noca router status
```

`claude-opus-4-8` is deliberate: NOCA's agent forces tool calls, which Claude Opus 5.5,
Sonnet 5.5 and Fable reject.

## 4. Create the Ubuntu desktop

```bash
noca vm create --service-tag "$NOCA_TAG"
noca vm list
```

Open the **View desktop** URL it prints to watch the desktop. Then put the VM's name from
`vm list` in place of `NAME` below:

```bash
TARGET_VM=NAME
noca vm test "$TARGET_VM"
noca vm services status "$TARGET_VM"
```

## 5. Create the agent sandbox and link it

If it offers to link a target interactively, say no; the next command does it.

```bash
noca sandbox create --name mybox --base-tag "$NOCA_TAG" --pull-policy always
noca sandbox link mybox "$TARGET_VM"
noca router probe mybox
```

## 6. Run a task

```bash
noca task start mybox --task-id first \
  --query 'Take a screenshot of the current desktop and describe what is visible. Do not change anything.'
noca task status mybox --task-id first
noca task events mybox --task-id first --limit 100
```

Run `task status` again until it finishes. If it is waiting for your approval:

```bash
noca task feedback list mybox --task-id first
noca task respond mybox --task-id first --request-id PASTE_ID --decision approve
noca task start mybox --task-id first
```

Then try your own tasks with a new `--task-id` and `--query`.

## Next time

Open Terminal and run:

```bash
bash
export DOCKER_HOST="unix://$HOME/.colima/default/docker.sock" PATH="$HOME/.local/bin:$PATH"
colima start
read -r -s -p 'Anthropic API key: ' ANTHROPIC_API_KEY; echo; export ANTHROPIC_API_KEY
noca gateway start && noca router start
```

## If something fails

- **Model errors (401):** the key is wrong or revoked. Make a new one and redo step 3, then `noca router stop && noca router start`.
- **Anything else:** copy the error into Claude and ask. The full official guide is
  [here](https://github.com/NVIDIA/NOCA/blob/main/hosted_docs/docs/quickstart/index.mdx).
