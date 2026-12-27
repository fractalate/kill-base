# Prepared next task: enemy capabilities and phases

The user accepted [KB-52](../tickets/history/KB-52.md) on 2026-12-27 (“this seems
good”), with limited manual confidence in Burning and an expectation that burn
damage and fire spread remain independently replaceable. KB-52 is Done; KB-27
stays open for KB-53. Current burn/spread operations are separate but still share
Runtime/Definition ownership; the status contract and KB-53 record that limitation
and the replacement requirement. No new balance policy or refactor was accepted.

The next coherent batch is [KB-61](../tickets/history/KB-61.md) plus
[KB-62](../tickets/history/KB-62.md), following KB-61's prepared-batch section.
KB-61 is ready; KB-62's dependency can be satisfied within the batch. Checks report
no changed or missing ticket/parent design sources. No next-batch implementation
has started; preparation is not an instruction to start it.

Purpose: make enemies shoot, attack areas, fly and change behavior in one playable
encounter, using their own authored capabilities and clocks.

## Continuation prompt

> Do the next thing: deliver the complete KB-61/62 enemy-capability and phase
> batch prepared on KB-61. Include independent enemy ranged/area attacks with
> explicit warnings, ground/flying collision classes, existing Freeze/contact
> restrictions, spawn-local and phase-local timing, monotonic HP-threshold phases
> with skipped transitions, and an existing-owner delayed-death chain. Include an
> editable side DEBUG encounter showing the combined behavior. Reuse actual
> targeting, ground geometry, Combat, status and casualty owners; keep burn damage
> and contact spread independently replaceable. Preserve accepted ordinary menus,
> solo/status/equipment journeys and scene/Theme/focus/semantic-flow authoring.
> Verify actual physics, GUI/input, graphical warnings/impacts, phase/death/source
> lifetimes, isolation and optional fixtures, then finish with the clean full
> suite. Leave delivered work awaiting my validation. Do not stop after the first
> ticket or helper.

Read the current enemy, Combat, status and UI authoring contracts linked by the
tickets. Their inspected paths are starting points, not prescribed new APIs.
Controlled fixture values and family pitches do not select release content or
settle KB-53/81's unrelated decisions; multiplayer architecture stays separate.

Brief manual test after delivery:
1. Intercept a ranged attack, then use a foundation as cover; expect first-hit
   collision, while an area attack reaches everyone inside its shown footprint.
2. Compare a mixed ground/flying crowd, then Freeze a flyer; expect cross-class
   overlap, solid obstacles and no frozen movement/contact.
3. Skip phase thresholds with one large hit, heal, then trigger the delayed death
   chain; expect only the final phase, no replay and one fuse/reward per casualty.

These new encounter checks are planned, not existing fixtures or completed tests.
The accepted ordinary Options slice remains accepted; KB-79/36 stay open for
separate Store/network/lifecycle/results work. No unrelated blocker is cleared.
