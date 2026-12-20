---
name: game-design-ticket
description: Search, plan, maintain and validate Kill Base tickets and epics. Use for queue, readiness, dependencies, closure and explicit reopen requests.
---

# Kill Base tickets

Use `tools/ticket` from the repository root. Each command supports `-h`. Keep queries read-only and design/ untouched.

- `next` lists ready tickets in ID order. Use epic Work order for recommendations. `list` includes blocked and pending work, epic counts and parents. Use `list --epics` for open epics only. Add `--all` to either listing for history.
- `search KB-10 --refs` finds inbound references across history, including metadata. `search "Core loss" --open` checks overlap. Add `--lines` for all matching lines. `show KB-22` reads a record. `check KB-22` reports readiness and changed or unavailable design sources for ticket and parent.
- `new "Title" --body -` reads Markdown from stdin. Use `--type epic` first, then `--epic KB-N` for children. Omit the body to create a skeleton. Write Overview, Work, Acceptance and How to test. Include scope, assumptions, design headings and relative links to ordered children.
- `update KB-N --depends-on KB-A KB-B --blockers "Decision needed and how to resolve it"` replaces supplied lists. Pass an empty option to clear. Include only active prerequisites. Remove them as soon as work unblocks, even before validation.
- On new/update, `--reviewed design/rules.md` records current hashes. Use only for reviewed, reconciled files. Compare SHA-256 before reading and after recording, repeating if changed. Preserve unavailable references and note gaps.
- Edit prose directly in open `tickets/history/KB-N.md`. Keep the header script-managed. Record results under Verification with **Awaiting user validation.** until the user tests. Replace that marker with reported failures during fixes.
- `close KB-N --confirmed --note "…"` requires explicit user acceptance of current work, including combined behavior for epics. Record confirmation and outcome. Use `--abandoned` instead only on user cancellation, with the reason. Reassess affected blockers with the user.
- **Reopen only when the user explicitly asks to reopen that record.** Use `reopen KB-N --user-requested --note "…"`. Never infer permission from a bug report or reopen related records automatically. Check dependencies after reopening.
- `validate` checks records, links and dependencies. Report conflicts without overwriting them. For overviews group by epic and status, separate standalone work, and identify blockers and next actions.
