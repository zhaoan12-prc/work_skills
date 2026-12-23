---
name: amd-gemini-agy-setup
description: Installs, configures, repairs, and verifies Google Antigravity CLI (agy) for Gemini models through the AMD LLM Gateway. Use for Gemini CLI or Agy installation, Gemini-4-Hydrogen or Gemini-4-Neon setup, Agy asking for Google sign-in, model not recognized errors, gateway 401/403/404 errors, changing the default Agy model, or Claude/Codex wrappers being bypassed after installing Agy.
---

# AMD Gemini (Agy) Setup

Run Gemini from the terminal with Google's Antigravity CLI, `agy`, through AMD's
OpenAI-compatible Unified gateway. Prove success with real requests.

## Required end state

- Official Agy is at `~/.local/bin/agy`; it updates itself there.
- The wrapper is `~/bin/agy`, mode `700`, and wins in `PATH`.
- The key is only in `~/.claude/amd-gateway.env`, mode `600`. The Claude wrapper
  uses the same file.
- The default model is `Gemini-4-Hydrogen`.
- A text request and a tool call both succeed.

The wrapper sets the gateway variables, so it works from csh, bash, and scripts
without per-shell configuration:

| Variable | Value |
|---|---|
| `AGY_LLM_GATEWAY_URL` | `https://llm-api.amd.com/Unified` (no `/v1`) |
| `AGY_LLM_GATEWAY_API_KEY` | the gateway key |
| `AGY_LLM_GATEWAY_WIRE_PROTOCOL` | `openai` |
| `AGY_LLM_GATEWAY_HEADERS` | `Ocp-Apim-Subscription-Key: <key>, user: <os-user>` |
| `AGY_LLM_GATEWAY_MODELS` | comma-separated models Agy may use |

## Safety rules

1. Never put a real key in this skill, a repository, chat, or test output. Do not
   print the env file or the `AGY_LLM_GATEWAY_*` values.
2. Do not run the vendor installer directly. It appends
   `PATH="~/.local/bin:$PATH"` to `~/.bashrc` and `~/.profile`, which bypasses the
   Claude, Codex, and Agy wrappers in `~/bin`. `install.sh` runs it with a
   temporary `HOME` to prevent this.
3. A new key passed to `install.sh` also changes the key Claude uses. Codex keeps
   its own copy in `config.toml`, so update that separately.
4. `--dangerously-skip-permissions` lets Agy run tools without asking. The
   healthcheck uses it only for one read in a temporary directory.
5. Do not claim success from configuration alone; run the healthcheck.

## Workflow

### 1. Install or reconfigure

```bash
bash work_skills/amd-gemini-agy-setup/scripts/install.sh [default-model]
```

The key is resolved from `AMD_LLM_GATEWAY_KEY`, then
`~/.claude/amd-gateway.env`, then stdin, then a hidden prompt. To use a key file:

```bash
AMD_LLM_GATEWAY_KEY="$(tr -d '\r\n' < <key-file>)" \
  bash work_skills/amd-gemini-agy-setup/scripts/install.sh
```

The script is safe to rerun and ends with the healthcheck.

### 2. Verify

```bash
bash work_skills/amd-gemini-agy-setup/scripts/healthcheck.sh [model]
```

### 3. Use

```bash
agy                                  # interactive, default model
agy --model Gemini-4-Neon            # another model
agy -p "Explain this repo"           # one-shot
AGY_DEFAULT_MODEL=Gemini-4-Neon agy  # override the default once
agy models                           # models enabled in the wrapper
```

The first interactive launch asks for a color scheme and the Terms of Service;
the user must complete these. The header should then read `Enterprise Gateway`.

To use a model outside the wrapper's list, set `AGY_DEFAULT_MODEL`, or edit
`models` in `~/bin/agy`. Use one that supports tool calls. To list everything the
gateway offers, without exposing the key:

```bash
( . ~/.claude/amd-gateway.env
  curl -s -H "Ocp-Apim-Subscription-Key: $AMD_LLM_GATEWAY_KEY" \
    https://llm-api.amd.com/Unified/v1/models )
```

## Failure diagnosis

- Google sign-in prompt: the wrapper was bypassed. Check that `which agy` is
  `~/bin/agy`; in an open csh session run `rehash`.
- `claude` or `codex` resolves to `~/.local/bin`: remove the
  `# Added by Antigravity CLI installer` block from `~/.bashrc` and `~/.profile`.
- `model ... not recognized`: the model is missing from `AGY_LLM_GATEWAY_MODELS`.
- `401` or `403`: the key is wrong or expired.
- `404 Resource not found`: the URL must end in `/Unified`.
- `426 ... will expire`: the model is being retired; choose a newer one.
- Key change ignored: restart open sessions. If `agy server status` shows an
  active server, run `agy server restart`.
- Certificate error: set `AGY_LLM_GATEWAY_CA_CERT` to the corporate CA bundle.

The Antigravity desktop app does not use this wrapper and is not covered here.
