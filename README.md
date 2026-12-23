# work_skills

Shared setup skills for AMD LLM Gateway tooling.

## Quick install

```bash
# Claude Code (Anthropic-compatible gateway)
AMD_LLM_GATEWAY_KEY='<secret>' bash work_skills/claude-amd-direct-setup/scripts/install.sh

# Codex CLI (Responses API gateway)
AMD_LLM_GATEWAY_KEY='<secret>' bash work_skills/amd-codex-cli-setup/scripts/install.sh

# Gemini via Antigravity CLI, agy (OpenAI-compatible Unified gateway)
AMD_LLM_GATEWAY_KEY='<secret>' bash work_skills/amd-gemini-agy-setup/scripts/install.sh
```

Codex and Agy can also reuse `~/.claude/amd-gateway.env` if Claude was installed first.

Restart existing Claude/Codex/Agy sessions after setup.

## Hyperloom launch workflow

`hyperloom-spur-container-launch` documents and audits the four-layer Hyperloom
launcher used with an existing Slurm allocation: login-node matrix dispatch,
`spur exec`, detached GPU Docker, and automatic Claude Code/SDK setup inside the
container.

```bash
bash work_skills/hyperloom-spur-container-launch/scripts/audit_workspace.sh \
  /path/to/hyperloom-launch-workspace
```
