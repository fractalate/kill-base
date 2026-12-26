# KB-25 stats — current contract

KB-25/45/46/47 are **user-accepted and Done**. The accepted work includes the architecture/readability and skill revisions;
this is the current contract. Accepted maps, geometry, encounters, entry/spawn, repairs/rebuilds,
Start-only launch, retained drafts, menu organization and UI authoring remain intact.

## Authoring stats

Open [`nao/defender.tres`](../game/packs/rosters/idols/defenders/nao/defender.tres).
`data.stats` contains Nao's **complete starting profile**, including pickup Reach.
`data.growth` contains only the values gained per level. Edit the pack and restart
F5 to apply changes to a fresh run. Active runs retain their resolved snapshots.
Changing a starting value requires no calculator, reward-definition or adapter edit.

Nao still starts with 100 maximum HP, 192 px/s, cadence multiplier 1, Recovery 0,
Reach 33 and Power 1.2. Growth remains provisional +5 maximum HP/+0.05 Power per
level. Provisional slot/offer counts (4), multipliers (1) and starting BP/lives (0)
are explicit pack values. These parameters do not imply implemented inventory,
Store, XP-level thresholds or building-strength/repair-effectiveness consumers.

Runner starting stats are likewise in its enemy pack: maximum HP 30, movement
82 px/s, cadence 1 and Recovery 0. It supports the stats it authors; additional
known stats can be authored when their consumers are introduced. Buildings retain
the accepted BuildingState writer and their existing pack durability fields.

Catalog validates required starting fields before Start, with resource/field
errors for missing/unknown/nonfinite/out-of-bounds values and nonintegral counts.
Legacy actor `hp`/`speed` fields are rejected so an ineffective duplicate field
cannot appear to control gameplay. Growth is intentionally optional/partial;
modifiers are intentionally partial. Shared calculation rules supply no starting
values. Reward definitions own pickup art rather than collector radius.

## Live owners and ports

There are three stats components:

| File | Responsibility |
| --- | --- |
| [`stat_set.gd`](../game/gameplay/stats/stat_set.gd) | Named stat rules; one evaluator; actor-local base values and owned modifier sources; detached snapshots. No timers or character tuning. |
| [`defender_stat_sources.gd`](../game/gameplay/stats/defender_stat_sources.gd) | Bind one Defender's pack/profile ID, absolute level growth and solo contributions to its StatSet. KB-57 owns equipment handles and metadata. |
| [`health_state.gd`](../game/gameplay/stats/health_state.gd) | One current-HP writer per Defender/Runner: damage, healing, Recovery and maximum clamps. KB-49 adoption seam. |

The live trace is `pack data.stats → Catalog.resolve → Content.data(lineup Defender ID) →
Participant.DefenderStatSources → StatSet → legacy.control / PrototypeRules /
HealthState / Drops.collect / HUD`. Runner uses its pack stats through the same evaluator and
health state. Actors' `hp` properties read HealthState, never definition defaults.
Current HP, XP and currency are outside the effective-stat calculation.

A source represents one owned contribution:

```gdscript
var boots = stats.create_source("equipment:boots")
boots.replace_modifiers([{"stat": "move_speed", "op": "flat", "value": 20.0}])
boots.replace_modifiers([{"stat": "move_speed", "op": "flat", "value": 30.0}])
boots.remove()
```

The second call replaces +20 with +30. Removal revokes the source. Duplicate
owners, foreign/revoked sources and shutdown sets reject mutation. Sources keep
weak references to their set and cannot retain its lifetime. A source is the one
stored modifier record; snapshots are detached projections. No public parallel
StatSet replacement API or duplicate equipment-metadata store is maintained.

`create_source(owner, {"temporary": true, "solo_only": true})` uses named options;
both flags are optional and default false. Temporary marks permanence accounting,
not expiry. Solo eligibility uses frozen `RunConfig.play_mode`, never difficulty
or connected count. A modifier for a stat absent from this actor's base is rejected.

Defender source ports are `set_level(absolute_level)` and
`set_solo_modifiers(modifiers)`. Level growth replaces `(level - 1) × growth`.
Cleared growth/solo contributions are removed; a fresh/cleared set has no empty
placeholder sources. **KB-57 supersedes the old equipment slot port:** the sole
run-owned loadout owns ID/level/instance/source metadata and uses existing
StatSet handles directly. See [the loadout handoff](KB-57-handoff.md).
Closed owners reject updates and return empty stat models; current-health
snapshots preserve their final values.

`freeze_permanent()` prevents changes to permanent sources. The KB-54 participant
owner retains the same stat set after physical removal, while the status owner
removes temporary effects at their original deadlines. `permanent_luck` uses the
same evaluator with temporary sources filtered out. Detached retention/expiry is
controlled fixture coverage; live disconnect/participant retention is now implemented by KB-54; team Luck/drop
policy remains KB-63. Physical actor removal no longer releases its stat owner;
run shutdown does.

## Evaluation, units and precision

`StatSet.DEFINITIONS` contains named `unit`, `minimum`, `maximum` and `rounding`
fields. It contains no default/base values. The calculator accepts explicit
nonempty actor subsets; Catalog requires the complete Defender contract and the
four current enemy-consumer stats. Snapshots contain only authored actor stats.

`bounded((base + sum(flat)) × max(0, 1 + sum(percent)) × product(multiply))`

`percent=.20` means +20%; `multiply=1.20` is an independent factor. Sort numeric
inputs within stages for acquisition-order-independent floating-point evaluation.
Clamp after composition; `floor` rounds discrete results down and `six_decimals`
rounds fractional results once to six decimal places. Modifier input must be a
known stat, an operation (`flat`, `percent`, `multiply`) and a finite value within
±10^12; multiplicative factors must be nonnegative. Rejection preserves the old
source. Products saturate at 10^300 to keep calculations/read models finite.

| Stat group | Unit / calculation envelope |
| --- | --- |
| `max_hp` | whole HP; 1–10^9 |
| `recovery` | HP/s; 0–10^6 |
| `armor`, `resistance`, `luck` | rating; 0–10^6, provisional envelope |
| `power`, `mind` | damage multiplier; 0–10^6, provisional envelope |
| `attack_speed` | cadence multiplier; .01–60 |
| `move_speed`, `reach` | px/s and pickup-radius px respectively; 0–10^6 |
| `xp_gain`, `repair_effectiveness`, `building_strength` | multipliers; 0–10^6 |
| `weapon_slots`, `gear_slots`, `offer_count` | whole counts; 1–2^53−1, numeric storage envelope, no final offer-size cap |
| `starting_bp`, `starting_lives` | whole starting amounts; 0–10^9 |

These envelopes remain provisional implementation limits. KB-48's formula
blocker was explicitly resolved on 2026-12-23; the approved damage/Luck policies
now consume these values through the [combat contract](../game/gameplay/combat/README.md).
No level-based Luck dilution is introduced.

`attack_interval_ticks(base_ticks)` is `max(1, ceil(base_ticks / attack_speed))`.
It drives Defender swings and Runner building melee. Rate changes preserve the
current deadline and affect the next formed attack. Contact cooldown remains an
independent authored property. Freeze/attack suppression belongs to KB-51 gates.
Weapon attack distance and repair proximity remain independent geometry properties.
Movement retains command-phase commitment before expiry; targeting, Recovery,
attack formation and collection use the later values in their existing phases.

## Health policies and KB-49 seam

Maximum increases preserve absolute current HP; decreases/removal clamp it.
A new actor starts full. Maximum changes, external healing and Recovery cannot
revive zero HP. These rules share one implementation for Defenders and Runners.

`advance_recovery(delta)` receives the 60 Hz authority delta before hits while
alive/injured. It accumulates fractional HP and applies whole points. Full/zero HP
clears the remainder; a Recovery change preserves an injured actor's remainder.
Solo pause stops ticks and expiry; multiplayer menus keep them running. There is
no timer/catch-up/HUD-driven healing. External `heal(amount)` is independent of
Recovery. Actual Defender Recovery emits `defender_recovered`.

KB-49's run-owned gateway adopts `damage/heal` results (`kind`, `attempted`,
`applied`, `hp`, `max_hp`) and retains the existing maximum observer and HP store.
Health disconnects before Stats shutdown; closed health snapshots retain their
final maximum and reject changes. Explicit `reset_for_setup` is diagnostic setup,
not revival gameplay. Dynamic building maxima and solo repair/strength consumers
now use [the building contract](../game/gameplay/buildings/README.md). Stat callbacks
preserve reconstruction and never bypass safe clearing.

## Read models and controlled content

`context.read_model(&"legacy")` retains HP/XP/BP/map/position and publishes:
`stats` (values, base/stages/units/bounds, sources/eligibility, permanent Luck),
`health`, `loadout` (profile ID, level, equipment IDs/levels), and `weapon`
(independent range, base/effective interval, next attack deadline). Reads and HUD
refresh are inert. KB-74 can use them without adding another calculator.

The controlled `defender.stats_rin` is a complete catalog profile with 80 HP, 240 px/s, Power .9,
cadence ×1.25, Reach 43.5 and Recovery 3. Mounted runs verify its actual travel,
cadence, healing and collection. Shipped Rin/independent participants are now implemented by KB-54, user-accepted and Done;
their separate pack profile is described in [KB-54 handoff](KB-54-handoff.md).
`gameplay/status/runtime.gd` now owns production expiry/stacking and capability
gates in the ordinary expiry phase. The former `tests/support/stat_status_probe.gd`
is removed; stats/participant checks and Stats DEBUG use the production owner.
See [KB-51](KB-51-handoff.md) for the current status API. Real equipment/stat gear now use the production KB-57 owner; solo
Store/profile and progression producers remain with their owning tickets.

## User reproduction

1. F5 → side DEBUG → **Stats fixture / gear, growth and Recovery**. Seed 41,
   no enemies. Escape → **Toggle stats fixture** resumes gameplay.
2. Controlled gear (+50 maximum HP, +20 Reach), level-3 growth and solo +25%
   movement apply, alongside a status (+100% cadence, 6 HP/s Recovery). Damage
   leaves current HP at 60/160 without free healing from increased maximum.
   Tokens 43 px away collect without walking. Movement is 240 px/s; swings use
   21 ticks. After the 600-tick status deadline, Recovery/cadence return to base.
3. Pause stops Recovery/expiry. Toggle again removes contributions, returning
   maximum to 100, movement to 192 and Reach to 33; current HP clamps as needed.
   Repeating on/off uses one status service and leaves zero cleared sources.
4. Return to DEBUG, then ordinary Single Player → retained map/pick/seed → Start.
   Stats are fresh. Repeat on A/B; Pause remains Resume/Choose map, with no Restart.
5. Stop, edit Nao's `data.stats.move_speed` in her pack and F5 → ordinary Start.
   Movement uses that value with no calculator or rewards edit. Restore the edit.

## Remaining owners

| Owner | Remaining work |
| --- | --- |
| KB-48/49 | User-accepted damage/critical calculation and health gateway; see the combat contract. |
| KB-50 | Casualty/attribution and delayed effect owner; revival/metrics remain KB-56/73. |
| KB-51/52/53 | KB-51 runtime/expiry/stacking/gates/read models are accepted and Done; named policies remain KB-52/53. No stats timer. |
| KB-54/55 | KB-54 is accepted and Done, including delivered adjacent commands/crowd integration; KB-55 broader device/remote criteria stay open. |
| KB-57/58/59 | Existing loadouts/stat gear plus independent weapon patterns and scoped event triggers; see the equipment contract. |
| KB-63/64/65 | Team Luck/loot, shared precise XP, thresholds, banked offers/progression. |
| KB-66/67 | Building strength/repair consumers user-accepted and Done (2026-12-26); [contract](../game/gameplay/buildings/README.md). Building activities remain KB-68. |
| KB-76/78 | Persistent profile/Store tuning, validation and transactions. |
| KB-73/74 | Metrics and richer live/pause views, preserving UI authoring. |

## Design review and verification

Scan `a67da332bd4dcb85c3ad0f9a3818f0bc154ac66faf004627803054498e6da782`:
no changes since last scan; repository-wide baseline remains pending. Relevant
rules were reviewed for this slice; KB-25/45/46/47 checks report no changed/missing
references. No global review acknowledgement or edits to design/ were made.

`tools/game-test stats_pipeline` covers pack completeness/legacy-field errors,
pack-only live authoring, scoped values, operations/precision/bounds, owned-source
replacement/removal, equipment/growth/solo/building/status composition, detached
Luck expiry, concurrent worlds, movement/cadence/Recovery/clamps/Reach, inert reads,
pause and repeated entry/toggle teardown. Shared skill updates pass quick_validate.
Final checks: **24/24 clean**, **21/21 without playtests**, **6/6 graphical**,
**5/5 focused**, both skills valid and **88 ticket records OK**. Commands/logs
are in [KB-25 Verification](../tickets/history/KB-25.md#verification).
Automated input is scripted/simulated; physical devices, human editor and network
validation remain unrun. No capacity/balance result is claimed. Downstream tickets in the ownership table
remain open; the user accepted closure of the delivered stats epic and children.


## Participant integration after stats acceptance

KB-54 now composes shipped Rin and independent retained participants from the
frozen lineup. `Participant` owns the existing stat/source/health objects; actor
removal retires only physics/entity identity. Disconnect freezes permanent
sources while status owners retain temporary expiry. Movement/attacks/targeting/
pickups/repair and detached views iterate participants, with one evaluator and
one current-HP writer. See [KB-54 handoff](KB-54-handoff.md) for provisional versus
controlled Rin values, actual results and remaining KB-55/56/63/64/84 ownership.
KB-54 and the delivered adjacent KB-55 slice are user-accepted on 2026-12-22;
KB-54 is Done, with KB-55/28 broader criteria open. KB-25/45/46/47 remain Done.


## Loadout integration (KB-57, user-accepted and Done)

The accepted Stats DEBUG now acquires/upgrades/removes controlled HP/Reach gear
through the production loadout, with its existing authored values preserved in
`tests/fixtures/equipment/health_wifi.tres`. Gear IDs/levels now come from that
owner, keyed by definition ID; no equipment metadata remains in this adapter.
`StatSet.create_source(owner, options, initial_modifiers)` publishes a validated
initial contribution atomically, and `preview_modifiers` uses the same evaluator
without mutation. Existing two-argument callers remain valid. See
[actual KB-57 results and traces](KB-57-handoff.md). Accepted stats, health policies
and KB-51 production expiry/stacking/gates remain unchanged.
