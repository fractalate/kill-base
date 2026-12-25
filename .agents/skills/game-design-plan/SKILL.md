---
name: game-design-plan
description: Turn a brief Kill Base game design request into an implementation plan recorded as a testable ticket or an epic with children. Use for game-design-implement-plan requests too.
---

# Plan game work

Use the brief to bound the change. Read the relevant material under the repository’s read-only design/ directory, inspect existing code and tests, and check open tickets for overlap. Cite design paths and headings so the user can trace each requirement. Capture each source digest at review time using the ticket skill. Populate `design_sha256` separately for the epic and each ticket with the files informing its scope. When reusing work, reconcile changed sources with existing acceptance criteria. If design/ is unavailable, leave the directory untouched and request the relevant excerpts for decisions that depend on them.

Use engineering judgment for routine technical choices. Ask focused questions when unresolved product policy or a consequential architecture choice changes the outcome or breakdown; explain the tradeoff and recommend an option when supported. Continue independent planning and record actual unresolved prerequisites as blockers on the affected work. Label assumptions and provisional tuning explicitly.

## Plan shape

Use [game-design-ticket](../game-design-ticket/SKILL.md) for all ticket operations. The ticket records are the plan. Reuse matching work and avoid duplicate plans.

- Choose one ticket when the outcome can be implemented and verified in one focused change.
- Choose an epic when several independently testable changes contribute to one outcome. Give the epic the overall approach, scope boundaries, ordered child links and an end-to-end playtest. Prefer child outcomes the user can try separately. For infrastructure, give a runnable check with an expected result.
- Use the ticket skill's implementation-handoff guidance for each child. Ground ready work in inspected code and existing checks; leave dependent APIs provisional until their owner lands. Describe required outcomes and cross-system invariants while leaving implementation structure open. Distinguish a preferred sequence from a hard dependency.

Return a concise overview, linked IDs, recommended starting point, parallel work and unresolved questions. Leave implementation to game-design-implement unless the user also requested it.
