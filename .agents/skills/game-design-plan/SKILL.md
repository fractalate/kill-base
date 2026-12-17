---
name: game-design-plan
description: Turn a brief Kill Base game design request into an implementation plan recorded as a testable ticket or an epic with children. Use for game-design-implement-plan requests too.
---

# Plan game work

Use the brief to bound the change. Read the relevant material through the repository's read-only design/ symlink, inspect existing code and tests, and check open tickets for overlap. Cite design paths and headings so the user can trace each requirement. Capture each source digest at review time using the ticket skill. Populate `design_sha256` separately for the epic and each ticket with the files informing its scope. When reusing work, reconcile changed sources with existing acceptance criteria. If design/ is unavailable, leave the link untouched and request the relevant excerpts for decisions that depend on them.

Ask focused questions about technical choices the design and code leave unclear. Explain the tradeoff and recommend an option when supported. Resolve choices that change the breakdown before committing to it. Continue independent planning and record any remaining decision as a blocker on the affected work. Label assumptions explicitly.

## Plan shape

Use [game-design-ticket](../game-design-ticket/SKILL.md) for all ticket operations. The ticket records are the plan. Reuse matching work and avoid duplicate plans.

- Choose one ticket when the outcome can be implemented and verified in one focused change.
- Choose an epic when several independently testable changes contribute to one outcome. Give the epic the overall approach, scope boundaries, ordered child links and an end-to-end playtest. Prefer child outcomes the user can try separately. For infrastructure, give a runnable check with an expected result.
- Each implementation ticket identifies relevant code or assets, concrete changes, prerequisites, acceptance criteria and reproducible user checks. Distinguish a preferred sequence from a hard dependency.

Return a concise overview, linked IDs, recommended starting point, parallel work and unresolved questions. Leave implementation to game-design-implement unless the user also requested it.
