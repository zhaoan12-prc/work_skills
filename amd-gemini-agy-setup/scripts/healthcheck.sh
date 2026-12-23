#!/usr/bin/env bash
# Verify the Agy wrapper, PATH order, and real gateway requests. Prints no secrets.
# Usage: healthcheck.sh [model]
set -uo pipefail

env_file="${HOME}/.claude/amd-gateway.env"
wrapper="${HOME}/bin/agy"
model_args=()
[[ -n "${1:-}" ]] && model_args=(--model "$1")
failed=0

pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; failed=1; }

[[ -x "${HOME}/.local/bin/agy" ]] && pass "official binary" || fail "official binary missing"
[[ -x "$wrapper" ]] && pass "wrapper" || fail "wrapper missing"
[[ "$(stat -c %a "$env_file" 2>/dev/null)" == 600 ]] && pass "key file mode 600" || fail "key file missing or not mode 600"

# All ~/bin wrappers must win over the official binaries in ~/.local/bin.
login_shell="$(getent passwd "$(id -un)" | cut -d: -f7)"
for name in agy claude codex; do
  [[ -x "${HOME}/bin/${name}" ]] || continue
  for shell_cmd in "bash -ic" "bash -lc" "${login_shell:-/bin/bash} -c"; do
    resolved="$($shell_cmd "which ${name}" 2>/dev/null </dev/null | tail -n 1)"
    [[ "$resolved" == "${HOME}/bin/${name}" ]] && pass "${name} via '${shell_cmd}'" ||
      fail "${name} via '${shell_cmd}' resolves to '${resolved}'"
  done
done

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work" || exit 1

reply="$(timeout 120 "$wrapper" "${model_args[@]}" -p "Reply with exactly: AMD_AGY_OK" </dev/null 2>&1)"
[[ "$reply" == "AMD_AGY_OK" ]] && pass "text request" || fail "text request: ${reply:0:400}"

# Random value: the answer can only come from actually reading the file.
secret="PINEAPPLE-${RANDOM}${RANDOM}"
echo "The secret word is ${secret}." >"${work}/secret.txt"
reply="$(timeout 180 "$wrapper" "${model_args[@]}" --dangerously-skip-permissions \
  -p "Read ${work}/secret.txt and tell me the secret word." </dev/null 2>&1)"
[[ "$reply" == *"$secret"* ]] && pass "tool call" || fail "tool call: ${reply:0:400}"

exit "$failed"
