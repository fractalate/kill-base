# Damage and health contracts (KB-48 / KB-49)

`run.combat` is the run-owned transaction gateway. `HealthState` remains the sole
current-HP store for each Defender/Runner; `World.BuildingState` retains building
HP/solidity. The gateway holds weak bindings, not another health/stat store.
Building combat stats are frozen pack data; dynamic building stats remain KB-66.

## Authored policies and attacks

The owning setting's `data.combat` requires all six fields:

```gdscript
{"version": "damage.v1", "scaling": "power_mind_multiplier",
 "defense": "hyperbolic", "defense_scale": 100.0,
 "luck_factor": 0.01, "rounding": "floor_total"}
```

These policies/constants are user-approved **provisional tuning**. Scale must be
positive; Luck factor nonnegative; all numbers finite. Unknown/missing fields or
policy versions fail Catalog validation. Constants are frozen through the same
setting → Catalog → resolved RunConfig → Content path as other authored values.
Change the setting resource and start a new run; existing runs keep their policy.

Every weapon level requires `critical_chance` and `damage`, alongside its existing
reach, arc and interval. Critical chance is a nonnegative ratio (`1.5` = 150%).
Damage is either a nonnegative scalar meaning **physical damage**, or a nonempty
component array such as:

```gdscript
[{"kind": "physical", "amount": 30.0}, {"kind": "fire", "amount": 10.0}]
```

Component records require exactly `kind` and `amount`. Supported kinds are
`physical`, `magical`, `fire`, `ice`, `electric`; elemental kinds do not implicitly
apply a status. Amounts are finite 0–1,000,000, including zero for explicit inert
components. Fractional damage is supported. Missing critical chance, unsupported
kinds/fields and nonfinite values fail preflight rather than defaulting.

Enemy packs author `contact` / `melee` with the same damage schema and require
`contact_critical_chance` / `melee_critical_chance`. Building guns use `damage`
and `critical_chance`. Enemy profiles and destructible buildings explicitly
author `power`, `mind`, `luck`, `armor`, `resistance` in `data.stats`.
Defenders already supply these through StatSet. Nonnegative 0–1,000,000 effective
stat bounds are unchanged; Power/Mind now have damage-multiplier units.

`damage_calculator.gd` is pure: physical × Power then `S/(S+Armor)`;
other components × Mind then `S/(S+Resistance)`. Chance is
`base × (1 + luck_factor × Luck) + marked_bonus`. No level or damage-range roll
is involved. Whole chances guarantee additive tiers; `sample < fractional_chance`
adds one more; multiplier is `1 + tier`. There is no balance tier cap. Inputs or
totals exceeding exact numeric storage (2^53−1) reject, never silently cap.

Marked bonus is an explicit target-local ratio (`.5` = +50 percentage points).
The same sample evaluates every component/ordinary target, including Marked
targets. Zero-base weapons stay noncritical from Luck alone; Marked can enable
them. KB-53 still owns named Marked application, magnitude, stacking and expiry.

Precise post-critical components sum before one final floor. Results expose
`raw`, `scaled`, `mitigated`, `resolved` and whole `applied` component values.
Whole component amounts use cumulative-prefix accounting so their sum equals
the floored total even for fractional components; ordering affects only this
accounting. Health settlement adds `hp_loss` per component, clipped in authored
order, and total `attempted`, `applied`, `overkill`, `hp`, `max_hp`, `lethal`.

## Lifetime and settlement

`form_attack(source_entity, owner_participant_or_null, damage, chance, stats,
optional_sample)` validates before issuing an AttackId or drawing RNG. Ordinary
attacks draw exactly one integer from `context.random.stream("combat")` and
divide by 2^32 to obtain [0,1). Explicit samples are internal DEBUG/test inputs;
no player command exposes this API. `AttackContext.snapshot()` returns detached
damage, source-stat snapshot, sample and scoped attribution. Source removal does
not erase an already formed attack's attribution.

`prepare_hit(attack, target_entity, optional_marked_bonus)` snapshots the
calculation against a living registered target. `settle_hit(request)` applies it
at most once; `hit(...)` is the immediate prepare/settle convenience. Ordinary
phase execution forms weapon, turret, contact and building hits before settling
any HP changes. Concurrent hits prepared while alive retain attempted damage
even if an earlier settlement is lethal; later actual loss is zero. A new hit
against an already-dead target rejects. Defense changes after preparation do not
rewrite a formed hit. Removed/foreign targets and unknown/retired attacks reject.

`retire_attack` releases its registry entry and invalidates outstanding requests.
Ordinary callers retire all attacks after settlement, including misses. Registry
bindings retire with physical entities. Solo pause blocks formation/settlement,
healing and Recovery; multiplayer menus keep the authority advancing. Shutdown
is idempotent and releases all bindings and attacks, including during events.

`heal(entity, amount)` rejects dead actors/buildings. Repair code alone passes
`reconstruction=true` for buildings, after the existing safe-site validation and
wallet payment. It reuses World.set_health so partial reconstruction, collision,
routes and markers retain their accepted behavior. `recover(entity, delta)`
delegates fractional accumulation/max clamps to HealthState. `protect_until`
is an explicit authority-tick gate, separate from the visual hit flash; KB-56
owns invoking it for revival.

Contact timing remains the enemy-owned dictionary keyed by Defender entity;
other enemies, projectiles, other Defenders and building melee do not share it.
Semantic damage events keep their existing kind/source/target fields and add a
detached `transaction`. Its attribution uses the enclosing event's run scope;
standalone service results include `attribution.run_id` and `target_id`.

## Casualties and delayed effects (KB-50)

`run.casualties` subscribes once to Combat's settled transactions. A lethal
transition creates one detached death record keyed by scoped entity lifetime,
removes movement collision immediately and queues delivery before calling views
or rewards. `entity_died`, enemy-only `enemy_died` and `casualty_rewarded` are
semantic events. Drops receives one committed reward receipt; duplicate receipts
and reentrant delivery cannot scatter more XP/BP. There is no parallel HP store.

Records preserve source/participant/attack IDs, position, rewards and resolved
Luck. Player-owned kills use that retained participant's current Luck; automated,
environmental and enemy-blast kills use every starting participant's average.
Disconnected participants retain frozen permanent sources while temporary sources
expire through StatusRuntime. This supplies Luck/attribution facts; probability
curves and treasure selection remain KB-63.

Enemy packs may explicitly author `death_effect` with exactly `delay_ticks`,
`radius`, `damage`, `critical_chance`, `affects_enemies`, `telegraph`. Delay is
0–10^9 authority ticks; radius is positive and at most 10^6. Damage/chance use the
existing schema. Telegraph is a required boolean, independent of rank. The
attack/stat snapshot is formed on death, so the actor can leave before detonation.
Blasts hit ground hitboxes in the area, including Defenders and buildings; enemy
damage is the explicit flag. Every chained death gets its own fuse/AttackId and
team attribution rather than inheriting a player kill's Luck.

The setting requires `data.settlement = {"effects_per_tick":64}` (integer 1–10000).
The budget is shared across repeated/reentrant calls in one authority tick. Due
work spills to following ticks without deletion. `has_due_work()` gates same-tick
outcome settlement; `blocks_clear()` also includes future hostile effects. KB-70
must consult it before granting a stage win. `settle()` also drains late repair
contact deaths before the existing outcome check. It does not implement victory,
revival or continuation voting.

`pending_effects()` and `death_count` are lightweight view ports; `read_model()`
provides detached audit records. Rendering does not copy the death history on each
frame. Shutdown cancels pending attacks and disconnects owned subscriptions.
All three new runtimes reject dependencies bound to a different run; rejected
binding cannot replace participant timers or add subscriptions.

Independent weapons and triggered gear use this pipeline; see their
[equipment contract](../equipment/README.md). KB-61/62 retain the wider enemy
capability/phase catalog. Controlled death effects are fixtures, not shipped
enemy balance.

## Reproduction

`tools/game-test combat_pipeline` uses KB-41 fixtures and the real calculator,
gateway, HP owners and callers. Controlled `tests/fixtures/combat/mixed_weapon.tres`
traces base 30 physical + 10 fire through Catalog → loadout → formed attack →
calculator → actual HP loss. Shipped naginata remains zero-base-crit provisional
tuning: Nao's base 30 × Power 1.2 now deals 36 HP, and level 2's 36 deals 43 HP.

Optional DEBUG → **Combat / mixed damage and shared critical sample** → Pause →
**Resolve mixed attack** shows 80 HP on P1 and 120 on the controlled +50-point
Marked target with sample .75. Repeat for 120 on both at .25. Each action heals
both before the next demonstration. The authored probe scene displays actual
transaction values and health bars. This is controlled calculator/HP evidence,
not shipped Marked status behavior or balance/physical-device validation.
