# Building maintenance and upgrade contract

`BuildingState` owns one record per authored `BuildingPlacement.placement_id`,
independent of its rectangle. It retains geometry, HP/maximum, explicit
`destroyed` / `reconstructing` / `operational` lifecycle, paid level, applied path,
applied effect and pending choices. Snapshots are detached. `World.hp` is a
read-only spatial projection for collision/combat callers, not a second HP store.
`World.set_health` adapts geometry to that identity and synchronizes collision.
Diagnostic setup can use this port; real rebuild completion goes through the
safe-clear transaction below. Editing geometry preserves an authored ID across
runs; a fresh run always starts from its frozen map/pack data.

`action_service.gd` binds as `buildings` in one RunContext. It receives explicit
world, participant, combat and wallet dependencies and narrow actor/gating/contact
ports. It owns action advancement; participant work fields retain the accepted
solo diagnostic projection. Participant IDs and starting order remain stable
when an actor leaves. Actor removal, disconnect, release, movement, knockback and
Core loss cancel holds. Ordinary damage does not. Solo pause freezes unfinished
work; multiplayer participant menus cancel only that participant's work while the
other seats and authority continue.

The ordinary control packet accepts optional boolean `upgrade` (omitted means
false). Local samples always provide it: **F / LB (L1)** upgrades and reopens a
paid pending choice; **E / RB (R1)** repairs. Simultaneous repair + upgrade intent
performs repair. Menu/device/focus cleanup clears both buttons. Moving during work
resets progress, even if collision prevents actual travel.

## Payments and reconstruction

Rewards settle before building work. Each work phase first commits repair
increments in starting participant order, then completed upgrades by finish tick,
participant ID, and building ID. Each participant has independent repair progress;
only one participant holds a building upgrade. Interrupted owners release before
new owners acquire. An unsuccessful or completed upgrade waits for button release
before another paid attempt. Starting/holding reserves no BP.

`TeamWallet.commit(cost, apply, metadata)` is the serial debit + mutation boundary.
It refuses nested debits, refunds failed safe-clear/heal operations, and records
successful transactions with sequence, kind, tick, participant and building IDs.
Its synchronous mutation callback emits no events. Gameplay emits semantic events
after the transaction. No choice popup appears on insufficient funds.

Repairs retain the existing `Rules.REPAIR` values: 6 HP / 1 BP / 24 ticks, within
16 pixels between ground footprints. Solo `repair_effectiveness` multiplies HP
restored per increment, rounds to nearest integer and clips at missing HP; zero
restoration spends nothing. Multiplayer uses the base rate. Reconstruction remains
passable and inactive until full HP. The last increment plans every living
Defender/enemy landing before any move or debit; an impossible exit leaves HP,
positions and BP untouched. Successful displacement uses ordinary contact rules
and adds no push damage. The existing navigation/route rules remain authoritative.

Solo `building_strength` scales applied maximum HP and gun Power/Mind. Maximum HP
floors and clamps to 1..10^9. An increase preserves absolute current HP; a decrease
clamps HP. During reconstruction a stat callback caps HP below the new maximum
and never makes the structure solid. Only an ordinary final safe-clear repair can
restore solidity. These are provisional strength consumers; future abilities
remain KB-68, and Store purchasing remains outside this batch.

## Authoring upgrades

Edit the owning building `.tres`, e.g.
[the turret Resource](../../packs/buildings/urban_japan/turret/building.tres).
Its `data.upgrades` is optional: absent or `[]` explicitly means maximum level 1.
There is no fallback upgrade, implicit price, duration or path effect. Catalog
preflight reports invalid resource/field data before Start.

| Field | Contract |
| --- | --- |
| `upgrades[n]` | Purchase level `n + 2`; exactly `cost`, `hold_ticks`, `paths`. |
| `cost` | Integer BP, 0..10^9, charged once on successful completion. |
| `hold_ticks` | Integer 1..10^6, uninterrupted authority ticks at 60 Hz. |
| `paths` | Nonempty dictionary keyed by nonempty String IDs; `base` is reserved. |
| Path effect | Exactly `label`, `max_hp`, `functions`, `gun`; complete applied values. |
| `max_hp` | Integer 1..10^9 before solo strength. |
| `functions` | Explicit unique nonempty tags; replace the previous categories atomically. |
| `gun` | `{}` for no attack; otherwise requires `attack` tag and exactly reach, damage, interval, critical_chance. |
| Gun values | Reach > 0 and <= 10^6, interval 1..10^6 integer ticks, shared valid damage components/scalar, critical chance 0..1. |

A single available path applies immediately. If the current path exists at the
next level it applies directly, without effect-choice UI. A first branching level
keeps the previous effect while storing the paid level and choices. Later steps
must continue every earlier path; divergent path lengths and arbitrary ability
selection are unsupported. No further purchase is available while a choice is
pending. Choices and applied effects survive destruction/reconstruction and actor
changes. `choose` commands carry building ID, paid level and path; the domain
rechecks live participant, stationary position, Core gating, proximity and the
pending option. A stale/duplicate/foreign-run command cannot charge or reapply it.

Example trace: turret level 2 `paths.heavy.gun.damage = 45` is captured by the
catalog into the final run config, paid by BuildingActionService, retained in
BuildingState.pending, and copied into the applied effect by `choose`. The action
service publishes operational attack sources; `WeaponRuntime.form_building_hits`
uses this descriptor for the shared immutable attack packet, target registry,
prepare/settle and retirement path. Its deadline is keyed by building ID and
survives an applied path change. No damage/cadence tuning lives in map scripts or
PrototypeRules. Tags feed `World.building_records` and real enemy queries.
Core loss gates maintenance without shutting down surviving weapons.

Shipped provisional tuning: level 2 costs **75 BP / 180 ticks** and level 3 costs
**120 BP / 240 ticks**. Turrets offer Standard / Rapid fire / Heavy shot at level 2,
then automatically follow that path to level 3. Barricades and the Core use one
Reinforced path. These are playtest values, not accepted release balance. Tests use
separate cloned Resources with 4/5-tick holds and a function-only bonus metadata
path; that fixture claims no implemented bonus activity.

## UI and reproduction

The editable `building_screen.tscn`, `building_focus.tres` and
`building_flow.tres` live under `presentation/ui/menus/buildings`; they use the
shared Theme and MenuScreen choice-list contract. `entry_flow.gd` adapts commands
and local device ownership. Choosing queues a command for the next command phase.
A pending menu runs the combat clock in solo and multiplayer, lets the owner move
to dismiss, rejects foreign GUI input, and closes on knockback or operator loss.
An active hold also exposes `upgrade_holds` (building ID/site, participant number,
completed ticks and configured total ticks). `presentation/ui/buildings/` contains
editable charge-card/display scenes; the shared Theme's `UpgradeCharge*` variations
own their appearance. Cards show UPGRADING, operator, fill, percent and remaining
time for every upgrader. The display follows authority snapshots without timers
or input and removes cards when holds reset/finish. Placement uses the authored
`upgrade_display.tscn::anchor_offset`, clamped within map bounds.
For example, the turret Resource's 180-tick hold becomes the charge bar maximum,
while participant work supplies its current value; changing the Resource changes
timing and display together.

The building displays its standalone level and separate CHOICE/path marker,
including during reconstruction. Other menus retain their accepted behavior.

For a human trial, open **DEBUG → Buildings / shared BP, repairs and
specializations**, then **Esc/Start → Next trial**. The first trial places P1
(keyboard/mouse) and P2 (pad 0) beside separate turrets with 100 BP. Hold F and LB;
one 75-BP completion wins, leaving 25 BP. Move out of the paid choice and have the
other Defender approach and hold the upgrade button to choose without repaying.
Fresh launch restores initial levels/paths. Subsequent Next trial actions set up
two repairers, a nearly rebuilt turret with P2/enemy overlaps, then Core loss with
surviving gunfire. The editable DEBUG probe labels the active controlled setup.

Automated checks: `tools/game-test building_maintenance building_ui repairs rebuild`.
The UI test drives real entry/InputEvent/GUI/command paths with simulated keyboard
and pad events; graphical mode checks painted panel pixels, bounds and control
nonoverlap. It covers pending destruction, reconstruction, owner departure and pad
takeover. The user accepted this batch and the charge feedback on 2026-12-26; physical-device/setup details were not reported. Full results
and log locations live on [KB-66](../../../tickets/history/KB-66.md) and
[KB-67](../../../tickets/history/KB-67.md).
