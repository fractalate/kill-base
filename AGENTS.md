# Kill Base working agreement

## “Do the next thing”

Treat this as an instruction to carry out the next coherent piece of work,
including implementation and verification, without requiring another pasted
handoff prompt. Announce the ticket or decision being handled and proceed.

- Use `tools/ticket` and the game-design-ticket / game-design-implement skills.
  Check current status, dependencies, blockers and parent Work order. Tickets
  are the authority for acceptance and progress; do not maintain a second queue.
- Prefer the next step in the current workstream. Resolve its actual prerequisite
  first; do not silently skip a blocked workstream for an unrelated easy ticket.
  Finish one independently verifiable outcome per request, with adjacent changes
  necessary to make it work. An explicit request for a batch permits that batch.
- If a real product decision blocks progress, give a concise concrete proposal
  and ask for the missing decision. Continue useful independent work while
  waiting. Never infer formula/policy approval from acceptance of another ticket.
- Read the active ticket, relevant parent/neighbor requirements and affected
  sections of the current contracts. Inspect actual code/callers/tests. Historical
  handoffs are starting points, not mandatory reading lists or frozen APIs.
- Complete the authorized work; leave new implementation awaiting user validation.
  “Done” or equivalent acceptance closes the delivered work through `tools/ticket`,
  with its actual validation limits recorded. It does not accept broader epics or
  deferred neighboring criteria. Reopen only on explicit user request.

## Current direction

KB-57 and its delivered stat-only adjacent KB-59 integration are accepted and
Done. Continue toward KB-48 → KB-49 → KB-50, then KB-58/59 as their prerequisites
allow. **KB-48's formula/Marked-policy blocker remains unresolved:** the next
step is a concrete policy proposal for approval, alongside independent contract/
fixture work. This file does not authorize choosing those policies. Recheck live
tickets and replace this paragraph when the direction changes; do not append a
running history here.

## Standing implementation requirements

- Keep `design/` and its symlink read-only. Follow the implementation skill's
  design freshness/review procedure; partial review is not global acknowledgement.
- Preserve accepted behavior and ownership. Consult `implementation/run-contracts.md`
  and `implementation/UI-authoring.md` for affected boundaries. Extend existing
  stat, health, status, equipment and other owners rather than creating competing
  stores, evaluators or timers. Keep deferred scope with its owning ticket.
- Preserve phase ordering, contact cooldowns, retained participants, concurrent
  run isolation, geometry/spawning, safe repair/rebuild and teardown. Preserve
  ordinary Start-only launch, retained drafts, solo pause versus multiplayer
  menus, optional DEBUG separation and independent scene/Theme/focus/flow authoring.
- Keep authored definitions/tuning with owning packs/resources. Require explicit
  supported data, distinguish fixtures from provisional shipped tuning, validate
  unsupported behavior and trace a representative authored value to a real consumer.
- Use KB-41 fixtures and `implementation/testing.md`. Run focused checks and
  relevant regressions/graphics for gameplay changes, then `tools/game-test --clean`
  and `tools/game-test --no-playtests`. Cover affected isolation, pause and
  repeated/reentrant cleanup boundaries. Distinguish simulated from physical input.
  Documentation-only changes need relevant document/tool validation, not game runs.
- Make new gameplay demonstrable through optional production-backed DEBUG when
  useful, with observable results rather than relying solely on console output.

## Keep handoffs small

Do not generate another long continuation prompt or repeat this agreement in
every ticket. Update the active ticket with the outcome, actual checks, a short
reproduction and material remaining decisions/owners. Link shared contracts.
Update a shared contract only where its live interface changed; touch neighbors
only when their concrete starting point or dependency changed. Create a separate
handoff only when substantial reusable API/authoring detail needs a home, and
keep that detail there instead of copying it into tickets and other handoffs.

Final replies should briefly state what changed, test results, how to see it and
whether it awaits validation. Record detailed logs in the ticket, not the reply.
