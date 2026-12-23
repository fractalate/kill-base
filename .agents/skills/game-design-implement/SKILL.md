---
name: game-design-implement
description: Implement or validate Kill Base tickets and epics, investigate playtest feedback and record results and design gaps.
---

# Implement ticketed work

Use [game-design-ticket](../game-design-ticket/SKILL.md) for ticket changes and the repository working agreement for “do the next thing” requests. From the repository root run `tools/ticket check KB-N`, read the active record and relevant parent criteria. Resolve ambiguous targets. Treat handoffs as starting points, checking current code and affected callers; read relevant contract sections rather than requiring every historical handoff. Make adjacent changes needed for a coherent outcome; record material discoveries, revised seams and follow-up ownership once. Preserve acceptance and distinguish newly requested product scope from necessary integration. For an epic, work through independently verifiable children and verify the combined behavior.

Start discovery with paths, symbols and relevant headings; expand when evidence needs it. Bound the combined output of batched reads, avoid unrelated tool discovery and reuse already-read context. Establish the required Godot/test environment early for game code changes; documentation-only work does not need engine setup. Migrate a small coherent path and check imports/types before extending a broad caller migration.

## Design

Keep design/ read-only. Start each implementation session with `python3 .agents/skills/game-design-implement/scripts/design_state.py`. Report changes since last scan separately from pending review. If scanning fails, report unknown freshness. Review pending sources together against rules, scenarios and technical decisions. Record affected tasks, tests and discrepancies before acknowledging a fully reviewed scan with `--review SCAN_ID`. Leave partial reviews pending. Review does not imply completion.

Report changed or missing ticket and parent references from `check`. Reconcile relevant sections with behavior and tests before refreshing hashes. Use sufficient ticket details when sources are unavailable. Flag unclear or conflicting guidance directly and under **Design feedback** on the active ticket with source heading, impact and proposed edit or question. Distinguish provisional choices. Resolve material conflicts with the user while continuing unaffected work. Fix violations of clear requirements.

## Implementation quality

Keep authored content and tuning with their owning packs/resources; shared mechanics should consume those choices through explicit contracts. Identify required data, optional data and intentional defaults. Avoid silent fallbacks or compatibility paths that conceal incomplete configuration or leave competing sources of truth. Add diagnostics proportionate to the task and preserve explicitly deferred work.

Prefer readable records with named fields when fields have distinct meanings. Name operations to reveal whether they create, query or mutate. Choose abstractions for concrete callers, ownership needs or invariants; simplify unnecessary forwarding, duplicated representations and speculative extension points. Comments should explain non-obvious reasons and invariants, while ordinary behavior should be apparent from the code.

Before handoff, trace a representative value from authored data through its owner and calculation to a real consumer. Review whether an author can understand and change that value without editing unrelated mechanics, and whether names, defaults and dependencies make the path clear. Simplify problems found in this review; functional tests alone do not establish implementation quality.

## Verification

- `tools/game-test --list` discovers headless tests. Run focused checks by substring, e.g. `tools/game-test repairs rebuild`. Before the final `tools/game-test --clean`, review the relevant ownership, phase/reentrancy, pause and teardown boundaries so integration fixes land before that fresh import, main launch and full suite. Repeat checks after code changes, failures or unresolved concerns. Use GODOT or `--godot` for a custom editor. Read detailed logs only when useful.
- Exercise relevant gameplay and visuals separately. Distinguish simulated input from hardware. Record actual results, failed checks, unrun checks, remaining manual steps and blockers. Keep incomplete work visible. Mark tested work awaiting user validation.
- Keep the active ticket's outcome, actual verification, short reproduction and remaining decisions concise; link shared contracts instead of duplicating standing instructions or writing another continuation prompt. Final replies should be brief. Close only after user confirmation.
