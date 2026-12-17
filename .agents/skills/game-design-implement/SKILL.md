---
name: game-design-implement
description: Implement and verify a Kill Base ticket or epic by KB ID or title, including dependency-aware execution and ticket updates.
---

# Implement ticketed work

Use [game-design-ticket](../game-design-ticket/SKILL.md) to resolve the requested work, assess readiness and maintain records. Clarify ambiguous targets. Check the parent, prerequisites, existing implementation and referenced design sections. Keep design/ and its symlink read-only.

## Design review

At the start of each implementation session run `python3 .agents/skills/game-design-implement/scripts/design_state.py` from the repository root. It scans Markdown under design/, skipping nested symlinks. The keys in implementation/design_state.json are relative to design/. A failed scan leaves the prior state intact. Report failures and treat freshness as unknown.

Report changes since the last scan separately from pending review. Review pending files together against rules, scenarios and technical decisions. Record affected tasks, tests and unresolved discrepancies in project tickets before running the same command with `--review SCAN_ID` using the printed ID. This acknowledges the entire scan, so leave partial reviews pending. Review never implies implementation or verification. Keep unfinished tickets visible even on unchanged scans.

## Ticket checks

Before implementing, compare current file hashes with `design_sha256` on the ticket and its parent. Report changed or missing paths. For a mismatch, review the relevant sections against the planned behavior and tests. Resolve material conflicts before proceeding with affected work. Record newly reviewed sources and refresh only reconciled entries under the ticket skill's rules.

If a source is unavailable, unverified or missing, use the ticket where sufficient and ask about any missing behavior that affects correctness.

- For a single ticket, stay within its scope. Report unmet prerequisites outside that scope. For an epic, work through ready children in dependency order, rechecking readiness after each closure. Continue independent children when others are blocked.
- Implement each outcome following repository conventions. Check acceptance criteria with focused tests and relevant regression checks. Exercise gameplay where supported. Record actual results, failed checks and remaining manual steps separately. Give the user precise instructions to reproduce the outcome.
- Mark tested work as awaiting user validation and keep it open and linked. Use the ticket skill to close as `Done` only after user validation or as `Abandoned` on user cancellation. Keep incomplete work open and record concrete blockers, including any required playtest that cannot be performed. Resolve design conflicts with the user before implementing disputed behavior.
- Verify the combined behavior against the epic's acceptance criteria and hand it to the user for validation. A single child request does not authorize implementing siblings.

Summarize changed behavior, IDs grouped by open, Done or Abandoned, verification results and how the user can test the change.
