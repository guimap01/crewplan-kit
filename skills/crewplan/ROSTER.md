# crewplan roster

The orchestrator reads this file in Step 5 (to route plan steps) and again in Steps 7 and 9
(dispatch order, reviewers, gate). It is the source of truth for which builder and reviewer
serve which domain; `SKILL.md` and `BUILDERS.md` mention the defaults only as examples. Adding
a specialist is a row here plus its agent file.

## Project override

If the repo being worked on has `.crewplan/roster.md`, read it too. Same format as this file.
A row there replaces the row here with the same `Builder`; a row with a new `Builder` is added
(`Order` values are only a sort key — ties keep roster order). `## Extra reviewers` entries are
added, and a `## Gate` section there replaces this one. Nothing else is inherited or merged. No such file →
this roster applies unchanged.

## Domains

`Order` is the dispatch order (lowest first; types before consumers). `Reviewer` is `—` when the
domain has no reviewer; its seams are then covered by `crewplan-contract-verifier` only.
Builders always run one at a time, in `Order`. Reviewers and verifiers run in one parallel wave.

| Order | Domain                                              | Builder                              | Reviewer                   |
|-------|-----------------------------------------------------|--------------------------------------|----------------------------|
| 1     | Shared TS types / DTOs / zod / GraphQL SDL (FE↔BE)  | `crewplan-shared-contracts-builder`  | —                          |
| 2     | DB schema / entities / migrations / repositories    | `crewplan-db-builder`                | —                          |
| 3     | NestJS modules / controllers / services / DTOs      | `crewplan-nestjs-builder`            | `crewplan-nestjs-reviewer` |
| 4     | React components / hooks / context / query wiring   | `crewplan-react-builder`             | `crewplan-react-reviewer`  |

Docs-only steps: see `SKILL.md` ("Docs-only steps").

Boundary verifier (any domain pair): `crewplan-contract-verifier`, one per `## Contracts` entry.

## Adding a specialist

1. Copy the closest `agents/crewplan-*-builder.md` (and `-reviewer.md` if the domain warrants
   one). Keep the skeleton; swap the domain rules. The builder's `## Rules` and the reviewer's
   checklist are one rule set in two phrasings, marked with matching `<!-- SYNC:<domain>-rules -->`.
2. Add a row above (or in a project's `.crewplan/roster.md` when the specialist is only for that
   repo). A cross-cutting reviewer (security, test quality) has no builder: add it under
   `## Extra reviewers` with the condition that spawns it.
3. Re-run `./install.sh` and start a new session so the agent registers.

## Extra reviewers

Default entry, in the format below:

`crewplan-agent-design-reviewer — when: git grep -lE 'createTool|registerTool|server\.tool\(|new Agent\(|new Mastra\(|\btool\(' -- <receipt files> prints a file`

It reads a changed tool against its sibling tools across the whole registry, so it runs even when
the builder was not an agent specialist (a NestJS builder adding an MCP tool). The condition is a
mechanical check the orchestrator may run itself, not a judgement about code; a file the grep
misses (a tool defined by another idiom) is added by the project's own roster entry. Docs-only
steps and test-only receipts never trigger it.

Format, one per line: `<agent name> — when: <mechanical condition on the receipt files or the plan>`.
A project's `.crewplan/roster.md` can switch an entry off with `<agent name> — off`.

The orchestrator spawns each entry whose condition holds, in the same parallel wave as the domain
reviewers, with the receipt files as `<path> — <builder>` pairs (union across builders). An extra
reviewer uses the same verdict vocabulary as a domain reviewer (`approved:` / `rework:`,
`unverified:`, `pre-existing`); its `fix-owner` is the builder that wrote the offending file.
Findings from a domain reviewer and an extra reviewer in the same wave go to that builder in ONE
re-dispatch, which is ONE round against the builder's domain cap. A reviewer that answers
`blocked:` did not review (for example its skill is not installed): log it in `## Progress`,
re-spawn once after fixing the cause, and if it blocks again list it as not run in the final
summary and set `gate: surfaced` instead of `gate: green`.

## Gate

The orchestrator runs typecheck and lint in Step 7 (baseline), and typecheck, lint, the affected
tests and each step's `Done when:` commands in Step 9 — agents never do. Affected tests that are
red in a file the builders did not touch are pre-existing; compare against the baseline.
Defaults when a project gives none: read the form from the project's `CLAUDE.md` / `package.json`.
A project's `.crewplan/roster.md` should state them:

- typecheck: `<command>`
- lint (check-only): `<command>`
- affected tests: `<command form, with the files substituted>`
- script: `.crewplan/gate.sh` (optional) — one check-only command that bundles the gate. The
  orchestrator runs it in Step 9 instead of the separate commands; the Stop hook re-runs it when
  `CREWPLAN_RUN_GATE=1` is set. Exit 0 = green. Must not write files, spend money, or touch a
  non-local database.
