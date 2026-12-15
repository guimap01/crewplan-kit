---
name: agent-tool-design
description: >
  Framework-agnostic checklist for designing the tools an LLM agent can call, and the agents that
  call them — one owner per capability, unambiguous names, descriptions that work as a complete
  manual, small structured results, typed failures, safe side effects, bounded tool surface, and
  testable tool selection. Use when adding or changing a tool, an agent's instructions, a
  sub-agent, or an MCP tool, in any framework (Mastra, AI SDK, MCP, LangChain, hand-rolled). Loaded
  by builders and reviewers of agent code; also usable directly. Not about the framework's API.
---

# Agent and tool design — principles T1–T11

Why this exists: the model picks a tool from names and descriptions alone. Two tools that read the
same data differently make it pick one, get a shape it did not expect, then call the other — extra
round trips, extra latency, wrong answers. The code can typecheck and pass tests and still fail
at runtime because a description was ambiguous. Treat these as correctness, not style.

Tags: `[docs]` = stated by a framework's official docs (Mastra docs, checked 2026-12);
`[practice]` = field experience, no official source. A project's own conventions win over a
generic rule here; name the override.

## The checklist

- **T1 — One owner per capability, reads included.** Before adding a tool (or an op on a
  multi-op tool), list every sibling that already returns or changes the same data, with
  `file:line`. If one exists, extend it or point to it; do not add a second way to read the same
  thing. A capability reachable two ways is a defect even when each description reads fine alone.
  `[practice]`
- **T2 — Names are unique across the whole surface.** A name is verb + specific object. A domain
  id, a tool id and an op name must not reuse one word for different data (a `calendar` domain next
  to a `plan.calendar` op). Generic verb families (`get_*`, `update_*`, `log_*`) need a scope in
  the name or the description. `[practice]`
- **T3 — The description is the complete manual.** Purpose and primary use, when to use it,
  **when not to** with a pointer to the right sibling (the pointee must exist and be the right
  one — verify), inputs, what comes back, edge cases. No usage taught in a system prompt instead.
  `[docs: concise purpose + primary use case; the rest practice]`
- **T4 — Inputs are self-explaining.** Descriptive field names; `.describe()` (or the framework
  equivalent) wherever units, format or allowed values are not obvious; enums over free strings;
  no flag that changes what the tool does (split the tool instead). `[docs: descriptive schema
  names; the rest practice]`
- **T5 — Results are small, structured and labelled.** Only the fields the model needs, units
  explicit, no raw database rows or whole records; use the framework's model-facing-output hook
  where it has one (`toModelOutput` in Mastra). `[docs]`
- **T6 — Failures are typed, never prose that looks like success.** Expected failures are either
  thrown or modelled in the output schema, with an actionable reason; the model must be able to
  tell failure from an empty result. Follow the project's failure convention if it has one. `[docs]`
- **T7 — Side effects are safe to repeat and gated.** A tool that writes needs an authorization or
  approval path, and must be idempotent (a resumed run re-executes the call; use an idempotency
  key) or non-retryable. Approval flags are not access control. `[docs]`
- **T8 — The tool surface per agent is bounded.** Count the tools an agent receives; many
  near-neighbours mean consolidate (one tool with ops) or load on demand (a tool-search
  processor, which costs a round trip). The docs give no numeric limit — use the project's own
  ceiling. `[docs: no limit; practice]`
- **T9 — Instructions state identity and constraints, tools carry their own manual.** Instructions
  may say which sibling to choose when, but never re-teach what a description already says, and
  every tool or sub-agent name they mention must exist exactly as registered (for example the
  generated `agent-<key>` names). `[docs]`
- **T10 — Delegation is explicit.** A sub-agent has a description with its purpose, its return
  format and when to use it; one capability has one owning agent; sub-agents do not get client
  tools. `[docs]`
- **T11 — Selection is testable.** A new or changed tool ships with a check that the right tool is
  chosen for two or three phrasings of the request and that its nearest sibling is not
  (deterministic checks like called/not-called, or a tool-call-accuracy scorer). `[docs]`

## When you build

Run T1 first, before writing code: the overlap list is part of your receipt. Then T2–T4 on the
name and description, T5–T7 on the code. Report the nearest sibling tool and how the two differ,
even when you concluded they do not overlap.

## When you review

Do not judge a tool alone — judge it against its siblings. Build the sibling list for the changed
tool (same domain nouns, same data), read their descriptions side by side, and ask: for the
request "<a realistic user phrasing>", could a selector reasonably choose either? Quote both
description lines as evidence. A pre-existing overlap that the change did not introduce is
`pre-existing`, reported once.
