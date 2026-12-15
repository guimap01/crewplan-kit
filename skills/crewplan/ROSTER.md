# crewplan roster

The orchestrator reads this file in Step 5 (to route plan steps) and again in Steps 7 and 9
(dispatch order, reviewers, gate). It is the only place that names domains, builders and
reviewers, so adding a specialist is a row here plus its agent file — `SKILL.md` does not change.

## Project override

If the repo being worked on has `.crewplan/roster.md`, read it too. Same format as this file.
A row there replaces the row of the same `Domain` here; a row with a new `Domain` is added; a
`## Gate` section there replaces this one. Nothing else is inherited or merged. No such file →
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

None by default. Format, one per line:
`<agent name> — when: <condition on the receipts or the plan, e.g. "any migration file in a receipt">`.
The orchestrator spawns each whose condition holds, in the same parallel wave as the domain
reviewers, scoped to the union of the receipt files it applies to.

## Gate

The orchestrator runs these itself, once, in Step 7 (baseline) and Step 9 (gate) — agents never do.
Defaults when a project gives none: read the form from the project's `CLAUDE.md` / `package.json`.
A project's `.crewplan/roster.md` should state them:

- typecheck: `<command>`
- lint (check-only): `<command>`
- affected tests: `<command form, with the files substituted>`
- script: `.crewplan/gate.sh` (optional) — a check-only script the Stop hook runs; exit 0 = green.
  Must not write files, spend money, or touch a non-local database.
