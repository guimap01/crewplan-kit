#!/usr/bin/env bash
# Claude Code Stop hook for /crewplan runs: a backstop that blocks ending a session whose plan
# shows builders dispatched but no terminal verdict after the last dispatch. The process itself
# (SKILL.md Step 9) is the primary mechanism; this only catches a skipped gate.
#
# Wire it in ~/.claude/settings.json (timeout in seconds, must exceed the gate script):
#   "hooks": { "Stop": [ { "hooks": [ { "type": "command", "timeout": 660,
#       "command": "~/.claude/skills/crewplan/stop-gate.sh" } ] } ] }
#
# A plan belongs to this session when its first line is `repo: <git toplevel of the session cwd>`
# (the orchestrator writes it in Step 5). Only plans modified in the last 12h are considered; the
# newest matching plan is checked. Plan lines it reads (`## Progress`):
#   `- dispatch: ...`                         a builder was dispatched
#   `- gate: green` | `- gate: surfaced` | `- stopped: <reason>`   terminal; counts only if it
#                                            comes AFTER the last `dispatch:` line
# Blocks (exit 2, message on stderr) at most once per stop attempt (`stop_hook_active`).
# Opt-in: with CREWPLAN_RUN_GATE=1 and an executable `.crewplan/gate.sh` at the repo root, the
# script runs (check-only, project-owned) and a non-zero exit blocks, even after `gate: green`.
# It runs repo code, so it is off by default — never enable it for a repo you do not trust.
set -u

input="$(cat)"
field() { # field <name> <type: bool|str>
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$input" | jq -r --arg k "$1" '.[$k] // empty' 2>/dev/null
  elif [ "$2" = bool ]; then
    printf '%s' "$input" | sed -n 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*\(true\|false\).*/\1/p' | head -1
  else
    printf '%s' "$input" | sed -n 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1
  fi
}

[ "$(field stop_hook_active bool)" = "true" ] && exit 0
cwd="$(field cwd str)"; [ -n "$cwd" ] || cwd="$PWD"
repo="$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null)" || exit 0

plans_dir="${CREWPLAN_PLANS_DIR:-$HOME/.claude/plans}"
plan=""
# newest first; portable (no find -printf)
for f in $(ls -t "$plans_dir"/crewplan-*.md 2>/dev/null); do
  [ -n "$(find "$f" -mmin -720 2>/dev/null)" ] || continue
  [ "$(head -1 "$f")" = "repo: $repo" ] || continue
  plan="$f"; break
done
[ -n "$plan" ] || exit 0

last_dispatch="$(awk '/^## Progress/{p=1;next} p && /^[[:space:]]*[-*][[:space:]]+dispatch:/{n=NR} END{print n+0}' "$plan")"
[ "$last_dispatch" -gt 0 ] || exit 0
last_terminal="$(awk '/^## Progress/{p=1;next} p && /^[[:space:]]*[-*][[:space:]]+(gate: (green|surfaced)|stopped:)/{n=NR} END{print n+0}' "$plan")"

terminal_ok=0
[ "$last_terminal" -gt "$last_dispatch" ] && terminal_ok=1

if [ "${CREWPLAN_RUN_GATE:-0}" = "1" ] && [ -x "$repo/.crewplan/gate.sh" ]; then
  to=""; command -v timeout >/dev/null 2>&1 && to="timeout 600"
  out="$(cd "$repo" && $to ./.crewplan/gate.sh 2>&1)"; rc=$?
  if [ $rc -ne 0 ]; then
    printf 'crewplan gate script failed (exit %s) for %s:\n%s\n' "$rc" "$plan" "$(printf '%s' "$out" | tail -40)" >&2
    exit 2
  fi
fi

[ "$terminal_ok" = 1 ] && exit 0

printf '%s\n' "crewplan run in progress ($plan): builders were dispatched but \`## Progress\` has no terminal line after the last \`dispatch:\`. If you are pausing or halting on purpose (waiting for the user, a cap, an unknown agent), append \`- stopped: <reason>\` or \`- gate: surfaced\`. Only if the Step 9 gate actually ran green, append \`- gate: green\`. Otherwise finish Step 9 first." >&2
exit 2
