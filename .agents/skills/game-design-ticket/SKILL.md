---
name: game-design-ticket
description: Open, inspect, update, close Kill Base tickets and epics, manage dependencies and blockers, and summarize open work in tickets/.
---

# Manage tickets

Use the repository root for paths. Treat design/ and its target as read-only.

## Storage

- Every ticket and epic has one permanent Markdown record at `tickets/history/KB-N.md`. Allocate the largest numeric suffix in history plus one, starting at KB-1. Both kinds share the sequence. Create exclusively and retry on collision. Preserve closed records and IDs.
- Each open record, including blocked work and epics, has a relative symlink `tickets/KB-N.md` pointing to `history/KB-N.md`. Closed records have no top-level link. Edit the canonical file directly.
- On mutations, check that affected links resolve to the right records and match status. Remove only the expected symlink. Report conflicting files or unexpected targets without overwriting them. Keep queries read-only and flag inconsistencies.

## Record format

Use YAML frontmatter with these fields. Replace the sample values with actual data.

```yaml
---
id: KB-1
title: "Show remaining base health"
type: ticket
status: open
conclusion: null
epic: null
depends_on: []
blockers: []
design_sha256: {}
---
```

- Type is `ticket` or `epic`. Open records have `status: open` and `conclusion: null`. On closure set `status: closed` and exactly one conclusion, `Done` or `Abandoned`. A child sets `epic` to the parent ID. Derive membership from history, including closed children. Epics have no parent.
- `depends_on` lists only open tickets whose unfinished work currently prevents this open ticket from proceeding. Derive reverse dependencies from open records only. Awaiting validation alone does not imply a blocker. Use `blockers` for unresolved external conditions or decisions, each with a concrete way to resolve it.
- A ticket is ready for implementation when open with no blockers, no active prerequisites and no pending user validation. Children inherit applicable blockers and active prerequisites from their open epic. Membership alone never requires waiting for the epic to close. Reject missing references and cycles, including prerequisites that require the parent to finish before a child can start.

Use an **Overview** for the goal, scope and design references, **Work** for implementation steps or the epic's ordered child links, **Acceptance** for observable criteria, and **How to test** for setup, actions and expected results. Keep unknowns explicit. Include **Verification** when results exist and **Resolution** on closure.

## Design versions

`design_sha256` maps each design file used by this record to its reviewed version. Use repository-relative keys such as `design/combat.md` and quoted, lowercase 64-digit SHA-256 hex values. Hash the complete raw file bytes reviewed, including line endings. Read and hash the same buffer, or verify matching `sha256sum` results before and after reading. If they differ, repeat the review on a stable version.

Leave the map empty when no files were reviewed. Identify unavailable references in the Overview. Never substitute a hash of a pasted excerpt or discard a recorded hash because a file is inaccessible. Preserve hashes during status changes. Update a digest only after reviewing the new version and reconciling the record with it.

## Operations

- Open from the supplied details. Check for overlapping open work first. Create the epic before its children and reconcile its Work links with their IDs. Keep links relative to history.
- Update current details in place. As soon as work stops blocking another ticket, remove its ID from the affected open record and reassess readiness. On closure, clear remaining references to that ID from open dependency lists. Leave closed records alone.
- When implementation is ready to test, record **Awaiting user validation** under Verification. Keep the record open and linked. If the user reports a failure, replace the pending marker with the issue and keep the ticket open through fixes and retesting.
- Close with `conclusion: Done` only after the user explicitly confirms the current work functions as expected. Agent checks alone cannot satisfy this requirement. Record the confirmation under Verification and the outcome under Resolution. Epics also require all children closed and user confirmation of the combined behavior.
- Close with `conclusion: Abandoned` when the user decides to discontinue the work. Record the reason under Resolution. Reassess open dependents and children with the user. Preserve unmet requirements as blockers or replacement work. Abandoned work never counts as delivered.
- Closure is final for both conclusions. Keep closed records unchanged. Create new tickets for resumed work, follow-ups or regressions.
- For an overview, show open IDs and titles grouped by epic with separate open, Done and Abandoned child counts and standalone tickets separately. List work awaiting user validation separately from ready work. Identify blocking IDs, external blockers and what each blocks. Show the next actionable items or state that none are open.
