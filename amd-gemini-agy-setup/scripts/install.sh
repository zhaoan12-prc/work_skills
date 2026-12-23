#!/usr/bin/env bash
# Install Google Antigravity CLI (agy) behind a wrapper for the AMD LLM Gateway.
# Usage: install.sh [default-model]
set -euo pipefail

model="${1:-Gemini-4-Hydrogen}"
env_file="${HOME}/.claude/amd-gateway.env" # shared with the Claude/Codex skills
wrapper="${HOME}/bin/agy"
official="${HOME}/.local/bin/agy"
path_line='export PATH="$HOME/bin:$HOME/.local/bin:$PATH"'
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! "$model" =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "Invalid model ID: ${model}" >&2
  exit 1
fi

resolve_amd_key() {
  local amd_key="${AMD_LLM_GATEWAY_KEY:-}"
  if [[ -z "$amd_key" && -f "$env_file" ]]; then
    # shellcheck disable=SC1090
    amd_key="$(set +u; source "$env_file"; printf '%s' "${AMD_LLM_GATEWAY_KEY:-}")"
  fi
  if [[ -z "$amd_key" && ! -t 0 ]]; then
    IFS= read -r amd_key || true
  elif [[ -z "$amd_key" ]]; then
    printf 'AMD LLM Gateway API key: ' >&2
    IFS= read -r -s amd_key
    printf '\n' >&2
  fi
  amd_key="${amd_key//[$'\r\n']/}"
  if [[ -z "$amd_key" ]]; then
    echo "API key cannot be empty." >&2
    return 1
  fi
  printf '%s' "$amd_key"
}

write_env_file() {
  local key="$1" current=""
  if [[ -f "$env_file" ]]; then
    # shellcheck disable=SC1090
    current="$(set +u; unset AMD_LLM_GATEWAY_KEY; source "$env_file"; printf '%s' "${AMD_LLM_GATEWAY_KEY:-}")"
    if [[ "$current" != "$key" ]]; then
      cp -p "$env_file" "${env_file}.backup.$(date +%Y%m%d-%H%M%S)"
      echo "Note: updating the key in ${env_file}; Claude uses this file too."
    fi
  fi
  if [[ "$current" != "$key" ]]; then
    mkdir -p "$(dirname "$env_file")"
    (umask 077; printf 'export AMD_LLM_GATEWAY_KEY=%q\n' "$key" >"$env_file")
  fi
  chmod 600 "$env_file"
}

install_official_binary() {
  if [[ ! -x "$official" ]]; then
    # The vendor installer prepends ~/.local/bin to PATH in the shell rc files,
    # which bypasses every ~/bin wrapper (claude, codex, agy). Give it a
    # throwaway HOME so the real rc files are never touched.
    local tmp_home
    tmp_home="$(mktemp -d)"
    mkdir -p "$(dirname "$official")"
    curl -fsSL https://antigravity.google/cli/install.sh -o "${tmp_home}/install.sh"
    HOME="$tmp_home" bash "${tmp_home}/install.sh" --dir "$(dirname "$official")" </dev/null
    rm -rf "$tmp_home"
  fi
  "$official" --version </dev/null
}

write_wrapper() {
  mkdir -p "${HOME}/bin"
  if [[ -f "$wrapper" ]]; then
    cp -p "$wrapper" "${wrapper}.bak.$(date +%Y%m%d-%H%M%S)"
  fi
  {
    printf '#!/usr/bin/env bash\nset -euo pipefail\n\n'
    printf 'default_model="${AGY_DEFAULT_MODEL:-%s}"\n' "$model"
    cat <<'BASH'
env_file="${HOME}/.claude/amd-gateway.env"
real_agy="${HOME}/.local/bin/agy"

if [[ -z "${AMD_LLM_GATEWAY_KEY:-}" && -f "$env_file" ]]; then
  set +u
  # shellcheck disable=SC1090
  source "$env_file"
  set -u
fi
if [[ -z "${AMD_LLM_GATEWAY_KEY:-}" ]]; then
  echo "AMD gateway key is missing: $env_file" >&2
  exit 1
fi
if [[ ! -x "$real_agy" ]]; then
  echo "Official Agy binary is missing: $real_agy" >&2
  exit 1
fi

export AGY_LLM_GATEWAY_URL="https://llm-api.amd.com/Unified"
export AGY_LLM_GATEWAY_API_KEY="$AMD_LLM_GATEWAY_KEY"
export AGY_LLM_GATEWAY_WIRE_PROTOCOL="openai"
export AGY_LLM_GATEWAY_HEADERS="Ocp-Apim-Subscription-Key: ${AMD_LLM_GATEWAY_KEY}, user: $(id -un)"
models="${AGY_LLM_GATEWAY_MODELS:-Gemini-4-Hydrogen,Gemini-4-Neon,Gemma-4-31B,Claude-Sonnet-5-5,Claude-Opus-5-5,Claude-Haiku-5-5,gpt-5.5,gpt-5.3-codex,gpt-6.2-sol}"
if [[ ",${models,,}," != *",${default_model,,},"* ]]; then
  models="${default_model},${models}"
fi
export AGY_LLM_GATEWAY_MODELS="$models"

# Add the default model only to new sessions: not to subcommands, resumed
# conversations, or calls that already choose a model.
use_default=1
if [[ $# -gt 0 && "$1" != -* ]]; then
  use_default=0
fi
for arg in "$@"; do
  case "$arg" in
    --model|--model=*|-c|--continue|-r|--resume|--resume=*|--conversation|--conversation=*|-h|--help|--version)
      use_default=0 ;;
  esac
done
if (( use_default )); then
  set -- --model "$default_model" "$@"
fi

exec "$real_agy" "$@"
BASH
  } >"$wrapper"
  chmod 700 "$wrapper"
}

ensure_path() {
  local shell_rc="${HOME}/.bashrc" resolved
  resolved="$(bash -ic 'command -v agy' 2>/dev/null </dev/null | tail -n 1 || true)"
  if [[ "$resolved" != "$wrapper" ]]; then
    printf '\n%s\n' "$path_line" >>"$shell_rc"
    echo "Added ~/bin to PATH in ${shell_rc}"
  fi
  bash -n "$shell_rc"
}

amd_key="$(resolve_amd_key)"
write_env_file "$amd_key"
unset amd_key AMD_LLM_GATEWAY_KEY
install_official_binary
write_wrapper
ensure_path
bash "${script_dir}/healthcheck.sh"

echo "AMD Agy setup completed. Default model: ${model}."
echo "Restart existing Agy sessions before use."
