#!/usr/bin/env bash
# Claude Code Stop hook for /crewplan runs. Blocks the orchestrator from stopping while a
# dispatched build has no recorded gate verdict, so the Step 9 gate cannot be skipped by prose.
#
# Wire it in ~/.claude/settings.json (or a project's .claude/settings.json):
#   "hooks": { "Stop": [ { "hooks": [ { "type": "command",
#       "command": "~/.claude/skills/crewplan/stop-gate.sh" } ] } ] }
#
# Behaviour:
#   - Exit 0 (let it stop) unless the newest crewplan plan file in $CREWPLAN_PLANS_DIR
#     (default ~/.claude/plans/crewplan-*.md) was modified in the last 12 hours AND its
#     `## Progress` shows a dispatch with no terminal line.
#   - Terminal lines the orchestrator appends: `gate: green`, `gate: surfaced` (cap hit, user
#     told), or `stopped: <reason>` (user stopped the run).
#   - Never blocks twice in a row (`stop_hook_active`), so it cannot loop.
#   - If `.crewplan/gate.sh` exists in the session's cwd, runs it (check-only, project-owned);
#     a non-zero exit blocks with its output so the orchestrator sees the real failure.
set -u

input="$(cat)"
active="$(printf '%s' "$input" | sed -n 's/.*"stop_hook_active"[[:space:]]*:[[:space:]]*\(true\|false\).*/\1/p' | head -1)"
[ "$active" = "true" ] && exit 0

cwd="$(printf '%s' "$input" | sed -n 's/.*"cwd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)"
[ -n "$cwd" ] || cwd="$PWD"

plans_dir="${CREWPLAN_PLANS_DIR:-$HOME/.claude/plans}"
plan="$(find "$plans_dir" -maxdepth 1 -name 'crewplan-*.md' -mmin -720 -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)"
[ -n "$plan" ] || exit 0

progress="$(sed -n '/^## Progress/,$p' "$plan")"
printf '%s' "$progress" | grep -qiE 'dispatch' || exit 0
printf '%s' "$progress" | grep -qE '^\s*[-*]?\s*(gate: (green|surfaced)|stopped:)' && exit 0

msg="crewplan run in progress ($plan): builders were dispatched but \`## Progress\` has no terminal line. Finish Step 9 — run the build gate yourself, then append \`gate: green\` (or \`gate: surfaced\` if a cap was hit and the user was told, or \`stopped: <reason>\`)."

if [ -x "$cwd/.crewplan/gate.sh" ]; then
  out="$(cd "$cwd" && timeout 600 ./.crewplan/gate.sh 2>&1)"
  rc=$?
  if [ $rc -ne 0 ]; then
    printf '%s\n.crewplan/gate.sh exited %s:\n%s\n' "$msg" "$rc" "$(printf '%s' "$out" | tail -40)" >&2
    exit 2
  fi
fi

printf '%s\n' "$msg" >&2
exit 2
