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
# Weapon step (all five properties and modifiers are required):
{"modifiers": [], "weapon": {"reach":52.0, "arc":120.0, "damage":30, "interval":42, "critical_chance":0.0}}
```

`modifiers` is always explicit; an empty array intentionally contributes no
stats and creates no empty source handle. Modifier names/operations/bounds use
StatSet. Weapon reach is attack geometry; `reach` in a modifier is pickup radius.
Interval is a positive integer in authority ticks; reach/arc are positive finite
numbers, arc ≤360. Those geometry/cadence values have a provisional validation
envelope ≤1,000,000. Damage now supports a nonnegative physical scalar or explicit
mixed components; `critical_chance` is a required ratio. See the
[combat authoring contract](../combat/README.md) for schema, bounds, approved
provisional Power/Mind/defense/Luck/Marked calculation and the final rounding rule.

All authored weapon numbers live in `steps`. Old top-level `MeleeWeapon`
reach/arc/damage/interval are now read-only projections of its first step;
Catalog's corresponding data fields are derived compatibility values. Edit
`naginata/weapon.tres::steps[1].weapon.reach` to change level 2; editing this pack
needs no gameplay/calculator/UI changes. Catalog deliberately serializes and
validates every level before Start. Missing fields, extra step/property keys,
unknown modifiers, nonfinite values, mismatched maximum/count, unsupported triggers and
unsupported pattern changes fail with source/field errors. `data.steps`/`data.maximum_level`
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

All equipped weapons remain active together during the run; players do not
select or cycle between them. Each weapon attacks automatically on its own
timing, so their attacks can overlap without needing to fire in lockstep.
Every equipped weapon is scheduled independently by `run.weapons`. The starter
retains the `Participant.weapon/swing_ready` facade; WeaponRuntime owns its live
deadline alongside every other `(participant, equipment instance)` deadline.
Upgrading preserves pending deadlines and in-flight snapshots; removal stops new
activations without deleting already fired attacks. No item is promoted into the
starter's identity. Loadouts remains the sole equipment/level/source owner.
Stat gear uses the same StatSet source handles and current Reach/Attack Speed
consumers, with one evaluator, HealthState writer and accepted StatusRuntime.

`tools/game-test loadouts stats_pipeline participants status_runtime` checks the
contract through KB-41's fixtures. See [handoff](../../../implementation/KB-57-handoff.md)
for actual results, numerical traces and DEBUG steps.

## Attack patterns (KB-58)

The five existing weapon fields stay required. Optional `weapon.pattern` selects
one of these complete records; unknown fields/behaviors fail Catalog validation:

```gdscript
{"kind":"sweep", "duration_ticks":4, "angles":[0.0]}
{"kind":"projectile", "speed":600.0, "lifetime_ticks":60, "pierce":3, "angles":[-5.0,5.0,180.0]}
{"kind":"area", "delay_ticks":2, "radius":80.0, "telegraph":true}
```

Omitting the pattern intentionally preserves the accepted full-sector single-tick
sweep. Omitted angles mean one forward shot; degree offsets allow a fan/backward
upgrade without turning the Defender. Sweep/projectile durations and pierce are
positive whole values; area delay may be zero; numeric fields are finite and at
most 10^6. Angles contain 1–64 finite offsets within ±360 degrees. Area telegraph
defaults false; it is not granted by rank or attack category.

Progressive sweeps follow the source during their authored window and hit an enemy
once per swing. Projectiles sweep ground segments in travel order, stop at solid
foundations/buildings and maintain one hit/pierce registry per projectile. Multiple
shots may each hit one enemy; the activation's critical sample is shared and its
completion reports unique targets. Areas use a captured origin and hit all eligible
enemy ground hitboxes once at their delay, independently of line cover. Frozen or
removed sources cancel live sweeps; already formed projectile/area effects retain
their own lifetimes. No renderer, animation frame or collision on a roof grants a
hit. Repeated calls at one tick cannot advance projectiles twice.

`Loadouts.weapons(participant_id)` returns detached current item descriptors.
`WeaponRuntime.form_hits` prepares hit requests; PrototypeRules settles those with
turret/contact/building requests, then `finish_tick` retires completed attacks.
Cadence changes affect the next deadline. `read_model()` and `weapon_swung` /
`attack_completed` provide independent direction, lifetime and visual snapshots.
CombatDisplay renders each activation separately and reads actual projectile
positions; it cannot mutate flight. The original instantaneous starter retains
its accepted cosmetic sweep animation.

## Triggered gear and Reach (KB-59)

Gear steps still require `modifiers`; they may add one `trigger`:

```gdscript
{"event":"attack_completed", "every":2, "cooldown_ticks":1, "max_depth":8,
 "effect":{"kind":"repeat_attack", "delay_ticks":3, "factor":0.5, "critical_policy":"inherit"}}
```

`run.gear` owns event counters/cooldowns by participant and equipment instance,
not levels or stat modifiers. Echoes use Combat with captured stats/aim/origin,
their own AttackId and explicit inherited critical sample. An ancestry key may
appear only once in a chain; max depth and a positive delay bound further work.
Queued repeats survive physical source removal, preserve player attribution and
do not follow a moved source. Removing/upgrading the triggering gear cancels its
queued repeats and revokes its owned temporary effects. Other participants remain
independent. Upgrade preserves the instance/counter/cooldown rather than stacking
another subscription.

The other supported effect is `{"kind":"status","definition": ...}` with a
complete StatusDefinition snapshot. `StatusDefinition.from_snapshot` validates
types/fields and policies; StatusRuntime owns application, expiry and stat handles.
No gear timer or alternate evaluator is added. Unsupported events/effects reject;
building-upgrade triggers require their later domain owner instead of a guessed
implementation.

`Drops.collect(position, reach, participant_id)` uses one distance test for XP/BP
and every explicitly registered pickup class. `register_kind` binds an owning
handler for healing, temporary, Freeze, Annihilation, Time Dilation, magnet,
treasure or artifact; unregistered behavior cannot be spawned/collected. New
tokens use `spawn_token`, and personal artifacts require their owner's ID. Large
Reach never changes weapon distance or admits another participant's artifact.
Bindings route collection only; KB-63/64 own each later pickup's complete effect,
drop/treasure policy, magnet sweep and XP sharing. All current XP/BP behavior stays
with its existing owners. Shutdown releases handler subscriptions and tokens.

`tests/fixtures/equipment/` contains controlled sweep/projectile/area, echo and
temporary-Power resources. These are **provisional fixtures**, not the selected
release weapon/gear catalog. `weapon_patterns` and `gear_triggers` trace those
authored steps through Catalog, loadouts, actual hits/HP and production status
expiry. Optional DEBUG → Battle systems → Pause → Next probe demonstrates the
same owners with live counters, moving shots, a chained fuse and Core loss.
