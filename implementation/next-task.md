# Prepared next task: building maintenance and upgrades

Prepared at the user's request for a larger coherent chunk. KB-55 is accepted
and Done. This batch is planned, not implemented.

Implement **[KB-66](../tickets/history/KB-66.md) and
[KB-67](../tickets/history/KB-67.md) together**, in that order, under
[KB-32](../tickets/history/KB-32.md). KB-66 is ready; its implementation supplies
KB-67's only active prerequisite. Continue into KB-67 without requiring an
intermediate user-validation round for KB-66. Keep each ticket's acceptance and
record the combined result for the user to playtest.

## Continuation prompt

> Do the next thing: implement the complete KB-66 + KB-67 building maintenance
> and upgrades batch. Deliver stable building identity/lifecycle, per-participant
> repairs/rebuilding, serial shared-BP spending, exclusive upgrade holds and
> persistent specialization choices, with integrated turret behavior and function
> tags. Carry the work through an end-to-end playtestable result and verification;
> do not stop after KB-66 or a service-only foundation. Follow AGENTS.md and the
> implementation/ticket skills, preserve accepted controls and menu ownership,
> and leave the completed batch awaiting my validation.

## Starting points and reviewable outcome

The detailed requirements remain on KB-66/67 and the parent. Start with
`game/gameplay/buildings/building_state.gd`,
`game/core/simulation/prototype_rules.gd::_maintain/_attacks`,
`game/gameplay/buildings/rebuild.gd` and
`game/gameplay/progression/team.gd`. Current building identity uses Rect2 keys and
the wallet is a simple BP balance; inspect and migrate affected consumers together.
Use the existing combat/equipment, health, stat and participant owners.

Make the combined behavior directly exercisable: two Defenders repair and upgrade
with limited shared BP; competing finishes spend once in stable order; a paid
pending specialization survives interruption, operator changes and destruction/
rebuild; another nearby Defender can complete it without repaying; operational
turrets and enemy targeting consume the applied result. Preserve safe final
solidification, ordinary contact, Core-loss maintenance gating and independent
player/menu controls. Expose the controls/choices through the existing editable
UI boundary, using a side DEBUG scenario for controlled reproduction as needed.

Keep authored upgrade prices, hold times and paths with their owning Resources.
Use existing tuning where defined; label controlled fixture values separately
from release balance and record unresolved product decisions without concealing
them in defaults. Do not make optional activity tuning a prerequisite for these
two tickets.

## Verification and boundaries

Inspect the real entry/input/GUI path as well as service transactions. Existing
focused checks include `repairs`, `rebuild`, `participants`, `stats_pipeline`,
`enemy_targets`, `weapon_patterns`, `core_wreck` and `local_menus`; discover new
checks with `tools/game-test --list` after adding meaningful batch coverage.
Verify the two 75-BP finishes / 100-BP case, repair spending during holds,
interruption and takeover, destroyed/reconstructing operation and blocked final
solidification. Finish with the required clean suite and relevant graphical/UI
checks, then provide a brief human playtest procedure and actual results.

KB-68 activities/XP and undefined activity durations/rewards remain with KB-68
and its actual prerequisites. Full stats/results, Store, networking, flying
capabilities and release-content balance retain their existing owners. KB-32
stays open until all its children and combined acceptance are complete.
