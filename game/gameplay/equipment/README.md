# Equipment authoring and loadouts (KB-57)

`loadouts.gd` is the sole run-owned equipment instance/level/source owner. The
controller binds it as `loadouts` after issuing retained participant IDs, before
the legacy gameplay bridge. Participants expose detached projections; neither
actors nor `DefenderStatSources` store inventory or equipment levels.

## Authoring

Gear uses `definition.gd`; the currently supported weapon uses `melee_weapon.gd`,
which extends that definition. Every resource requires `id`, `kind`, explicit
`maximum_level` and `steps: Array[Dictionary]`. Gear requires `data.name`.
Weapons require `sprite` and registered frame metadata. `data.associated_defender`
is optional descriptive gear metadata validated as a Defender ID; it never
restricts acquisition to that Defender. Frozen setting pools govern eligibility.

The first step is acquisition at level 1. Each later entry is the complete
replacement contribution at the next level. The number of entries must equal
`maximum_level`, including acquisition. There is no generated upgrade formula.

```gdscript
# Gear steps, authored in the gear's own .tres:
[{"modifiers": [{"stat":"reach", "op":"flat", "value":10.0}]},
 {"modifiers": [{"stat":"reach", "op":"flat", "value":20.0}]}]
# Weapon step (all four properties and modifiers are required):
{"modifiers": [], "weapon": {"reach":52.0, "arc":120.0, "damage":30, "interval":42}}
```

`modifiers` is always explicit; an empty array intentionally contributes no
stats and creates no empty source handle. Modifier names/operations/bounds use
StatSet. Weapon reach is attack geometry; `reach` in a modifier is pickup radius.
Weapon damage and interval are positive integers, interval is authority ticks;
weapon reach/arc are positive finite numbers, arc ≤360. Weapon numeric values
have an explicit provisional validation envelope ≤1,000,000. These are supported
scalar sweep properties, not new combat formulas.

All authored weapon numbers live in `steps`. Old top-level `MeleeWeapon`
reach/arc/damage/interval are now read-only projections of its first step;
Catalog's corresponding data fields are derived compatibility values. Edit
`naginata/weapon.tres::steps[1].weapon.reach` to change level 2; editing this pack
needs no gameplay/calculator/UI changes. Catalog deliberately serializes and
validates every level before Start. Missing fields, extra step/property keys,
unknown modifiers, nonfinite values, mismatched maximum/count, triggers and
pattern changes fail with source/field errors. `data.steps`/`data.maximum_level`
are rejected duplicates of the exported fields. No incomplete-content fallback
is applied. Runtime snapshots ignore later Resource edits.

The naginata's three levels and Wi-Fi/coffee's three levels are **provisional
shipped tuning**, not finalized balance. The setting explicitly includes both
stat gear definitions. Gear still starts empty. `tests/fixtures/equipment/`
contains **controlled fixtures**, including the old Stats DEBUG HP/Reach values;
these are not shipped Wi-Fi behavior. Rehearsal Sneakers' movement trigger is
not implemented by Canned Coffee.

## Production API

Use `context.read_model(&"loadouts")`, keyed by participant slot, or
`run.loadouts.snapshot(participant_id)`. Each has equipment keyed by definition
ID and `tracks.weapons/gear` with effective `capacity`, `used`, `over_capacity`.
Equipment includes local `instance`, `level`, `maximum_level`, track and current
step, with no live handles. Identity is `(run, participant, instance)`; removal
and reacquisition issue a new instance. One copy per definition per participant
is supported; no replacement, duplicate copies or slot ordering policy is chosen.

`preview(participant_id, id)` returns an accepted/rejected value. Accepted
previews include the exact before/after steps, machine-readable
`replace_stat_modifiers` and `set_weapon_property` effects, and effective stat
`before/after/deltas` computed with the existing StatSet evaluator. Replacement
arrays express mixed flat/percent/multiply contributions exactly. These
projections are inert and detached. No arbitrary behavior description can claim
an effect the runtime does not support.

`candidates(participant_id)` returns all currently legal next steps, removing
maxed equipment and acquisitions without room. It does not roll choices or
spend entitlement. KB-65 owns that authority and must retain/revalidate these
values, rather than granting clients unrestricted equipment commands.

Submit `Command` to `loadouts`, operation `acquire`, `upgrade` or `remove`, with
exactly these fields from the current preview/read model:

```gdscript
{"id":"gear.portable_wifi", "revision": model.revision,
 "stat_revision": model.stat_revision, "from_level": item.level, "instance": item.instance}
# For acquisition, from_level and instance are both 0.
```

Gameplay adapters enqueue; synchronous DEBUG/tests use `context.submit`.
Boundary authority/membership/value validation runs first. The owner then checks
schema, revisions, exact owned level/instance, connected/permanent eligibility,
frozen pool, maximum and the item's own track. It always applies the next
fixed step; callers cannot supply effects or skip levels. Invalid, stale,
duplicate, maxed, frozen and full-track requests leave levels, sources, counters
and semantic events unchanged. Success emits `equipment_changed`. Replacing
one owned source never stacks old and new bonuses or consumes another slot.
Stats are published once on acquisition with initial modifiers, after committing
the equipment read model; reentrant mutation rejects and shutdown stays safe.

Capacity is the existing effective `weapon_slots`/`gear_slots`, including the
Defender profile, growth and active sources. **On capacity loss, retain every
item and contribution, report over-capacity, and block new items in that track
until used < capacity.** Existing upgrades and explicit removals remain legal.
This is an explicit implementation policy pending wider design review, not
silent item loss or an invented automatic replacement rule.

Physical removal retains equipment. Connected nonphysical participants may
progress; disconnect freezes all permanent equipment changes while accepted
StatusRuntime continues temporary expiry. No death/disconnect drops are added.
Removal is a trusted integration/DEBUG operation, not an ordinary sell/drop UI.

Only the existing starter is scheduled by the legacy gameplay path. Its current
step controls actual sweep reach/arc/damage/interval; pending deadlines survive
upgrades. Other acquired weapons have production instances but scheduling and
patterns remain KB-58. Removing the starter stops that path; no other weapon is
automatically promoted. KB-59/50 own event-triggered gear and attribution.
Stat gear uses the same StatSet source handles and current Reach/Attack Speed
consumers, with one evaluator, HealthState writer and accepted StatusRuntime.

`tools/game-test loadouts stats_pipeline participants status_runtime` checks the
contract through KB-41's fixtures. See [handoff](../../../implementation/KB-57-handoff.md)
for actual results, numerical traces and DEBUG steps.
