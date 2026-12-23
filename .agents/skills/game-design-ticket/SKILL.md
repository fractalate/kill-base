---
name: game-design-ticket
description: Search, plan, maintain and validate Kill Base tickets and epics. Use for queue, readiness, dependencies, closure and explicit reopen requests.
---

# Kill Base tickets

Use `tools/ticket` from the repository root. Each command supports `-h`. Keep queries read-only and design/ untouched.

- `next` lists ready tickets in ID order. Use epic Work order for recommendations. `list` includes blocked and pending work, epic counts and parents. Use `list --epics` for open epics only. Add `--all` to either listing for history.
- `search KB-10 --refs` finds inbound references across history, including metadata. `search "Core loss" --open` checks overlap. Add `--lines` for all matching lines. `show KB-22` reads a record. `check KB-22` reports readiness and changed or unavailable design sources for ticket and parent.
- `new "Title" --body -` reads Markdown from stdin. Use `--type epic` first, then `--epic KB-N` for children. Omit the body to create a skeleton. Write Overview, Work, Acceptance and How to test using the handoff guidance below. Link ordered children from the epic.
- `update KB-N --depends-on KB-A KB-B --blockers "Decision needed and how to resolve it"` replaces supplied lists. Pass an empty option to clear. Include only active prerequisites. Remove them as soon as work unblocks, even before validation.
- On new/update, `--reviewed design/rules.md` records current hashes. Use only for reviewed, reconciled files. Compare SHA-256 before reading and after recording, repeating if changed. Preserve unavailable references and note gaps.
- Edit prose directly in open `tickets/history/KB-N.md`. Keep the header script-managed. Record results under Verification with **Awaiting user validation.** until the user tests. Replace that marker with reported failures during fixes.
- `close KB-N --confirmed --note "…"` requires explicit user acceptance of current work, including combined behavior for epics. Record confirmation and outcome. Use `--abandoned` instead only on user cancellation, with the reason. Reassess affected blockers with the user.
- **Reopen only when the user explicitly asks to reopen that record.** Use `reopen KB-N --user-requested --note "…"`. Never infer permission from a bug report or reopen related records automatically. Check dependencies after reopening.
- `validate` checks records, links and dependencies. Report conflicts without overwriting them. For overviews group by epic and status, separate standalone work, and identify blockers and next actions.

## Implementation handoffs

Keep the active ticket sufficient to resume: outcome, relevant entry points/owner, actual verification, short reproduction and material remaining decisions or neighboring ownership. Scale detail to complexity. Link current shared contracts instead of copying their contents, accepted-ticket lists, standing instructions or test setup. Do not append another full continuation prompt. Create a separate handoff only for substantial reusable API/authoring detail; store that detail once and link it. Update neighboring tickets only when their actual dependency or starting point changed.

Keep acceptance observable and starting points advisory. Inspect affected callers, make necessary adjacent changes, preserve real compatibility constraints and distinguish new product scope. Do not freeze incidental class layouts or invent signatures for unimplemented predecessor APIs; label proposed seams and keep distant work at outcome/interface level.

For authored features, identify the data location/owner and a representative edit-to-consumer trace. Document material required/optional fields, intentional defaults and invalid/unsupported behavior in the owning authoring contract. Distinguish controlled fixtures, provisional shipped tuning and unresolved decisions; retain real blockers without requiring approval for routine implementation choices.

Record actual check results/log locations and relevant unrun/manual checks; distinguish simulated input from hardware. Mark future checks as planned, never as existing harness filters. Keep affected isolation/timing/teardown evidence and design discrepancies visible without repeating the whole implementation narrative.
