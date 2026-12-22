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

Write enough current context to avoid rediscovery, scaled to the work. Replace generic instructions with the relevant entry files/symbols, state owner, caller or neighboring service, important invariant and a useful existing check. Cite source paths/headings for required behavior. Label new modules and unimplemented predecessor APIs as proposed. Link the shared contract or predecessor for evolving details rather than predicting signatures. Give ready work concrete starting points; keep distant work at outcome/interface level and refresh it when its prerequisites land.

Keep acceptance about observable behavior. Starting points and suggested slices are advisory: engineers should inspect affected callers and neighboring systems, choose a coherent approach and make adjacent changes needed to satisfy the outcome. Explain actual compatibility constraints and scope exclusions; do not imply a file allowlist, freeze an incidental class layout, or split work merely to make tickets smaller. Independent outcomes can be separate tickets; coupled changes can stay together.

For authored features, identify where data is edited, its authoritative owner and a representative editing workflow. Record material required/optional fields, intentional defaults and invalid-input behavior. Acceptance should cover the authoring outcome as well as runtime behavior when both matter. Scale this detail to the change; leave routine structure and validation mechanics to implementation judgment.

Distinguish shipped content from controlled fixtures, required behavior from provisional tuning, and a recommendation from an unresolved decision. Name the neighboring owner when a concern belongs elsewhere. Preserve real decision blockers; routine implementation choices do not require new approval. Record discoveries and adjust the plan when evidence changes it, without weakening acceptance or silently adding product scope.

Give a focused verification command when one exists, the behavior it checks, and remaining integration/manual checks. Mark future checks as planned, never as existing harness filters. Include relevant isolation, timing or teardown cases where ownership crosses a boundary. Keep environment/setup instructions and common migration rules in one linked source. Do not repeat the portfolio, whole design documents or speculative implementation plans in every child.
