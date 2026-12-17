---
name: game-design-implement
description: Implement or validate Kill Base tickets and epics, investigate playtest feedback and record results and design gaps.
---

# Implement ticketed work

Use [game-design-ticket](../game-design-ticket/SKILL.md) for ticket changes. From the repository root run `tools/ticket check KB-N`, read the requested record and relevant parent criteria. Resolve ambiguous targets. Keep a single ticket scoped to its work. For an epic, work through ready children independently and verify the combined behavior.

## Design

Keep design/ read-only. Start each implementation session with `python3 .agents/skills/game-design-implement/scripts/design_state.py`. Report changes since last scan separately from pending review. If scanning fails, report unknown freshness. Review pending sources together against rules, scenarios and technical decisions. Record affected tasks, tests and discrepancies before acknowledging a fully reviewed scan with `--review SCAN_ID`. Leave partial reviews pending. Review does not imply completion.

Report changed or missing ticket and parent references from `check`. Reconcile relevant sections with behavior and tests before refreshing hashes. Use sufficient ticket details when sources are unavailable. Flag unclear or conflicting guidance directly and under **Design feedback** on the active ticket with source heading, impact and proposed edit or question. Distinguish provisional choices. Resolve material conflicts with the user while continuing unaffected work. Fix violations of clear requirements.

## Verification

- `tools/game-test --list` discovers headless tests. Run focused checks by substring, e.g. `tools/game-test repairs rebuild`. Run `tools/game-test --clean` for a fresh import, main launch and full suite. Use GODOT or `--godot` for a custom editor. Read detailed logs only when useful.
- Exercise relevant gameplay and visuals separately. Distinguish simulated input from hardware. Record actual results, failed checks, unrun checks, remaining manual steps and blockers. Keep incomplete work visible. Mark tested work awaiting user validation.
- Summarize behavior, affected IDs by status, verification and precise reproduction steps. Close only after user confirmation.
