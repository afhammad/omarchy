#!/bin/bash

# The menu opens on its last guard answers and refreshes them on every open.
# The refresh waits for the menu to show, so it must still run once the menu
# shows, and right away for a summon of a menu that is already showing. A
# guard of a user row counts its runs in a file.

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

require_quickshell "menu guard refresh"

setup_scratch_shell
runs="$SCRATCH_HOME/guard-runs"
mkdir -p "$SCRATCH_HOME/.config/omarchy/extensions"
cat >"$SCRATCH_HOME/.config/omarchy/extensions/omarchy-menu.jsonc" <<'JSONC'
{
  "guard-probe": {"label": "Guard probe", "when": "printf 'x' >> \"$HOME/guard-runs\"", "action": "true"}
}
JSONC

start_scratch_shell
wait_scratch_shell

guard_runs() {
  local size
  size=$(stat -c %s "$runs" 2>/dev/null) || size=0
  echo "$size"
}

# Waits up to 5s for the guard to have run more than <count> times.
wait_guard_runs_above() {
  for _ in {1..500}; do
    (( $(guard_runs) > $1 )) && return 0
    sleep 0.01
  done
  return 1
}

# Batches from shell startup, or one queued behind a batch in flight, keep
# adding runs after the action that caused them. Waits up to 15s until the
# guard has not run for 1.5s, so the next action is the only cause left.
wait_guards_settled() {
  local last now stable=0
  last=$(guard_runs)
  for _ in {1..150}; do
    sleep 0.1
    now=$(guard_runs)
    if (( now == last )); then
      (( ++stable >= 15 )) && return 0
    else
      stable=0
      last=$now
    fi
  done
  return 1
}

# Summons until the plugin answers: its IPC target registers asynchronously.
summoned=""
for _ in {1..80}; do
  [[ $(scratch_ipc shell summon omarchy.menu '{"menu":"root"}' 2>/dev/null || true) == "ok" ]] && { summoned=1; break; }
  sleep 0.1
done
[[ -n $summoned ]] || { sed -n '1,120p' "$SCRATCH_LOG" >&2; fail "menu summons in a scratch shell"; }
wait_scratch_layer omarchy-menu mapped || fail "menu maps after the first summon"
scratch_ipc_quiet shell hide omarchy.menu
wait_scratch_layer omarchy-menu absent || fail "menu hides after the first summon"
wait_guards_settled || fail "guards settle after the first open"

before=$(guard_runs)
[[ $(scratch_ipc shell summon omarchy.menu '{"menu":"root"}') == "ok" ]] || fail "menu summons"
wait_scratch_layer omarchy-menu mapped || fail "menu maps"
wait_guard_runs_above "$before" || fail "an open runs the guards once the menu shows"
pass "an open runs the guards once the menu shows"
wait_guards_settled || fail "guards settle after an open"

before=$(guard_runs)
[[ $(scratch_ipc shell summon omarchy.menu '{"menu":"root"}') == "ok" ]] || fail "menu summons while it shows"
wait_guard_runs_above "$before" || fail "a summon of a showing menu runs the guards again"
pass "a summon of a showing menu runs the guards again"
