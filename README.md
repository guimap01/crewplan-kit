# crewplan-kit

Orchestrated **plan → build → verify** tooling for Claude Code. Two skills share one shape:
a planning phase that fans out cheap read-only subagents, an orchestrator that owns the contracts
between them, specialist builders that execute against those contracts, and a read-only gate that
verifies the result before anything is called done.

- **`/crewplan`** — code work. Investigators locate, builders write React/NestJS/DB code, a
  contract verifier and domain reviewers gate the seams.
- **`/uiplan`** — design-led single-file UI work. Researchers cite real products, a design lead
  writes a row-by-row spec, fresh reviewers gate it, and the builder validates every row live in
  Chrome.

Version-controlled here so it survives machine changes; symlinked into `~/.claude/` so it runs
live. **Standalone agents use bare `subagent_type`** (`crewplan-react-builder`, not `plugin:crewplan-react-builder`)
— this is a dotfiles repo, **not** a Claude plugin, so the bare names the skill dispatches keep
working unchanged.

## Layout

```
agents/                                 # spawnable agent personas (bare subagent_type)
  crewplan-investigator.md              #   haiku read-only locator (planning phase)
  crewplan-web-researcher.md            #   sonnet read-only — live docs / community fixes / prior art (planning phase)
  crewplan-shared-contracts-builder.md  #   sonnet — FE↔BE types/DTO/GraphQL (contract authority)
  crewplan-db-builder.md                #   sonnet — ORM schema/migrations/repositories
  crewplan-nestjs-builder.md            #   sonnet — NestJS modules/services/controllers
  crewplan-react-builder.md             #   sonnet — React components/hooks/context
  crewplan-contract-verifier.md         #   sonnet read-only — post-build integration gate
  crewplan-react-reviewer.md            #   sonnet read-only — step-9 react domain review
  crewplan-nestjs-reviewer.md           #   sonnet read-only — step-9 nestjs domain review
  uiplan-researcher.md                  #   sonnet read-only — one cited research question per spawn
  uiplan-design-planner.md              #   opus — point of view, row spec, content pack
  uiplan-design-reviewer.md             #   opus read-only — usability + taste gate (D1–D9)
  uiplan-structure-planner.md           #   sonnet — DOM/semantics, owns the selector registry
  uiplan-visual-planner.md              #   sonnet — tokens, fonts, libraries, motion
  uiplan-frontend-reviewer.md           #   sonnet read-only — feasibility gate (F1–F10)
  uiplan-builder.md                     #   sonnet — writes index.html row by row, chrome-validated
  uiplan-visual-qa.md                   #   sonnet read-only — final visual gate (V1–V8)
skills/crewplan/
  SKILL.md                              # the /crewplan orchestrator procedure
  BUILDERS.md                           # roster + contract/deviation protocol reference
  ROSTER.md                             # domain -> builder -> reviewer table, order, gate; repo override: .crewplan/roster.md
  stop-gate.sh                          # optional Stop hook: blocks ending a run with no gate verdict
skills/uiplan/
  SKILL.md                              # the /uiplan orchestrator procedure
install.sh                              # symlinks every agents/*.md and skills/*/ into ~/.claude/
```

## Install

```sh
git clone <this-repo-url> ~/crewplan-kit
cd ~/crewplan-kit
./install.sh            # symlinks agents/ + every skills/<name>/ into ~/.claude/
```

Restart Claude Code (or start a new session) so the newly-linked agents register. Override the
target with `CLAUDE_HOME=/path ./install.sh`.

## How it works

1. `/crewplan <task>` — decompose → parallel haiku `crewplan-investigator` fan-out + a mandatory
   `crewplan-web-researcher` wave (live docs, community fixes, prior art) → synthesize a plan with
   `## Research`, `## Contracts` (boundary shapes + owners) and per-step `Done when:` criteria.
2. After approval, dispatch builders in dependency order
   `shared-contracts → db → nestjs → react` (sequential — they mutate the tree). Each builder
   conforms to its boundary contract or halts with a `deviation:` the orchestrator brokers.
3. Post-build gate (one parallel read-only wave): `crewplan-contract-verifier` diffs both sides
   of each boundary against the contract, while
   `crewplan-react-reviewer` / `crewplan-nestjs-reviewer` audit each dispatched builder's
   receipts against its domain rule checklist (quoted evidence per finding, checklist verdict
   even when clean). Mismatches and blocker/major findings loop back into the broker —
   bounded (3 broker rounds per boundary, 2 review rounds per domain), then surfaced to you.

Every builder's **Definition of Done** requires green **unit + integration** tests it wrote
(e2e is forbidden). Full detail in `skills/crewplan/BUILDERS.md` and `skills/crewplan/SKILL.md`.

## Updating

The installed files are symlinks, so edits to files in this repo are live immediately. After
editing, `git commit` + `git push` to save. **Always re-run `./install.sh` after pulling** — a
pull can rename or add agent files, and the installer both links new ones and prunes symlinks
left dangling by renames. Then restart Claude Code so the agent registry refreshes.

### Optional: Stop hook

`skills/crewplan/stop-gate.sh` stops the orchestrator from ending a session after builders were
dispatched but before `## Progress` has a terminal line (`gate: green` / `gate: surfaced` /
`stopped: <reason>`). It never blocks twice in a row and ignores sessions with no dispatch. If the
repo has an executable `.crewplan/gate.sh` (check-only), the hook runs it and blocks on failure.
It is not installed automatically; add it to `~/.claude/settings.json`:

```json
{ "hooks": { "Stop": [ { "hooks": [ { "type": "command",
  "command": "~/.claude/skills/crewplan/stop-gate.sh" } ] } ] } }
```

### Per-project roster

Add `.crewplan/roster.md` to a repo (same format as `skills/crewplan/ROSTER.md`) to add or
override domains, extra reviewers and the gate commands for that repo only.

### Troubleshooting

- **Moved the repo?** Old symlinks point at the previous path and the pruner only recognizes
  links into the *current* repo dir — delete stale `crewplan-*` links in `~/.claude/agents/`
  manually, then re-run `./install.sh`.
- **`/crewplan` reports an unknown `crewplan-*` agent?** The repo and the installed links are
  out of sync — re-run `./install.sh` and restart the session.

## Uninstall

```sh
rm ~/.claude/agents/{crewplan-investigator,crewplan-web-researcher,crewplan-shared-contracts-builder,crewplan-db-builder,crewplan-nestjs-builder,crewplan-react-builder,crewplan-contract-verifier,crewplan-react-reviewer,crewplan-nestjs-reviewer}.md
rm -rf ~/.claude/skills/crewplan
```
(These remove the symlinks only; the repo copies stay.)
