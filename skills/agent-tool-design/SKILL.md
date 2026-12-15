---
name: agent-tool-design
description: >
  Framework-agnostic checklist for designing the tools an LLM agent can call, and the agents that
  call them — one owner per capability, unambiguous names, descriptions that work as a complete
  manual, small structured results, typed failures, safe side effects, bounded tool surface, and
  testable tool selection. Use when adding or changing a tool, an agent's instructions, a
  sub-agent, or an MCP tool, in any framework (Mastra, AI SDK, MCP, LangChain, hand-rolled). Loaded
  by listing it in the `skills:` of builders and reviewers of agent code (the Mastra builder and
  reviewer do); also usable directly. Not about the framework's API.
---

# Agent and tool design — principles T1–T12

Why this exists: the model picks a tool from names and descriptions alone. Two tools that read the
same data differently make it pick one, get a shape it did not expect, then call the other — extra
round trips, extra latency, wrong answers. The code can typecheck and pass tests and still fail
at runtime because a description was ambiguous. Treat these as correctness, not style.

Tags: `[mastra-docs]` = stated by the Mastra docs (mastra.ai/docs, checked 2026-12) — one
framework's docs, not a universal authority;
`[practice]` = field experience, no official source. A project's own conventions win over a
generic rule here; name the override.

## The checklist

- **T1 — One owner per capability, reads included.** Before adding a tool (or an op on a
  multi-op tool), list every sibling that already returns or changes the same data, with
  `file:line`. If one exists, extend it or point to it; do not add a second way to read the same
  thing. Two ways to the same data is a defect that has to be justified; a correct `Not for` line
  is the minimum mitigation (a reviewer rates that `minor`, a smell to merge later), merging them
  is the fix, and two ways with no separating guidance is the real finding. `[practice]`
- **T2 — Names are unique across the whole surface.** A single-purpose tool is verb + specific
  object; a multi-op tool is a domain noun whose ops are verb + object. A domain
  id, a tool id and an op name must not reuse one word for different data (a `calendar` domain next
  to a `plan.calendar` op). Generic verb families (`get_*`, `update_*`, `log_*`) need a scope in
  the name or the description. `[practice]`
- **T3 — The description is the complete manual.** Purpose and primary use, when to use it,
  **when not to** with a pointer to the right sibling (the pointee must exist and be the right
  one — verify), inputs, what comes back, edge cases. Concise: stay inside the project's size
  ceiling. Nothing about *this tool's* usage lives only in a system prompt (T9 covers what
  instructions may say). `[mastra-docs: concise purpose + primary use case; the rest practice]`
- **T4 — Inputs are self-explaining.** Descriptive field names; `.describe()` (or the framework
  equivalent) wherever units, format or allowed values are not obvious; enums over free strings;
  no boolean or mode flag that silently changes what or where the tool acts (split the tool
  instead). An `op` selector on a deliberate multi-op tool is the exception, when each op is
  described as its own unit. `[mastra-docs: descriptive schema
  names; the rest practice]`
- **T5 — Results are small, structured and labelled.** Only the fields the model needs, units
  explicit, no raw database rows or whole records; use the framework's model-facing-output hook
  where it has one (`toModelOutput` in Mastra). `[mastra-docs]`
- **T6 — Failures are typed, never prose that looks like success.** Expected failures are either
  thrown or modelled in the output schema, with an actionable reason; the model must be able to
  tell failure from an empty result. Follow the project's failure convention if it has one. `[mastra-docs]`
- **T7 — Side effects are safe to repeat and gated.** A tool that writes needs an authorization or
  approval path, and must be idempotent (a resumed run re-executes the call; use an idempotency
  key) or non-retryable. Approval flags are not access control. The gate often lives outside the
  tool file (middleware, runtime context): the reviewer follows the call path to find it and uses
  `unverified:` only if that path is unreadable. `[mastra-docs]`
- **T8 — The tool surface per agent is bounded.** Count the tools an agent receives; many
  near-neighbours mean consolidate (one tool with ops) or load on demand (a tool-search
  processor, which costs a round trip). The docs give no numeric limit; use the project's own
  ceiling. Without one, a reviewer reports T8 as `minor` at most. `[mastra-docs: no limit]`
- **T9 — Instructions state identity and constraints, tools carry their own manual.** Instructions
  may say which sibling to choose when, but never re-teach what a description already says, and
  every tool or sub-agent name they mention must exist exactly as registered (in Mastra, the
  generated `agent-<key>` / `workflow-<key>` names). `[mastra-docs]`
- **T10 — Delegation is explicit.** A sub-agent has a description with its purpose, its return
  format and when to use it; one capability has one owning agent; sub-agents do not get client
  tools (Mastra rule). `[mastra-docs]`
- **T11 — Selection is testable.** Advisory (`minor` at most). A new or changed tool ideally has
  a check that the right tool is chosen for two or three phrasings and that its nearest sibling
  is not. Mastra offers called/not-called checks and a tool-call-accuracy scorer; those need a live
  model, so they belong to the project's eval pipeline, never to the crewplan gate. The mocked
  form is an assertion on registration and description text. `[mastra-docs: scorers exist]`
- **T12 — Identity and trust come from the runtime, not the model.** The user, tenant or athlete
  id is read from the session or request context, never from an argument the model supplies;
  text returned by an external source or another tool is untrusted data, not instructions.
  `[practice]`

## When you build

Run T1 first, before writing code. Then T2–T4 on the name and description, T5–T7 and T12 on the
code. Report the nearest sibling tool and how the two differ in your receipt, where its format has
a place for it (the Mastra builder's `nearest-sibling:`), even when you concluded they do not
overlap.

## When you review

Do not judge a tool alone — judge it against its siblings. Build the sibling list for the changed
tool (same domain nouns, same data), read their descriptions side by side, and ask: for the
request "<a realistic user phrasing>", could a selector reasonably choose either? Quote both
description lines as evidence. A pre-existing overlap that the change did not introduce is
`pre-existing`, reported once.
