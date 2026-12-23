# Enemy state and targeting (KB-60)

Runner owns motion, footprint geometry and its existing contact/melee deadlines.
StatSet/HealthState still own effective stats/current HP. `enemy_state.gd` owns
spawn time, the frozen spawn assignment and the current detached target result;
`target_query.gd` is the sole priority evaluator. Damage never changes aggro.

Definitions author `priorities` and `after_core`. The nearest eligible target in
the **first matching entry** wins; stable participant/placement IDs break ties.
The accepted strings remain `nearby_defender`, `defender`, `core`, `building`,
`wall`, `turret`, `attacking_building`, `nearby_rebuild`, `rebuild`, plus
`assigned_defender`, `assigned_building`, `destination`. Explicit records add:

```gdscript
{"kind":"function", "tag":"bonus"}
{"kind":"building_type", "id":"urban_japan.turret"}
```

Unknown rules, rank values or enemy behavior fields fail Catalog validation.
Ordinary/regular, elite and boss are metadata; rank selects no targeting logic,
warning, attack or phase. The wider capability/phase schema remains KB-61/62.

`World` adapts living retained participants and current building records into
values. A building with reconstructed HP is eligible but inactive/passable;
zero-HP rubble is ineligible. Function matching requires an operational building.
Destructible packs explicitly author `data.functions`; BuildingState's
`set_functions(site, tags)` replaces the current unique tags atomically. A hybrid
may contain both `attack` and `bonus`; removing one immediately changes matching.
Pending specialization alone does not grant a function. KB-66/67 retain actual
building actions/upgrades; they must update this existing owner, not infer tags
from sprites or maintain another targeting store.

`EnemyState.assign({"participant_id": serial, "building_id": placement_id})`
commits at most once. Assigned entries skip a lost target without rerolling.
Optional definition `assignment_policy` is `none` (the intentional default),
`random_building` or `random_defender`; selection uses the run's waves RNG once
at spawn. A map's `one_per_participant` encounter instead supplies actual starting
participant IDs independently of difficulty. These IDs remain assigned through
crossing paths, damage and departures. Queries filter dead/removed participants.

Every query reconsiders current function/lifecycle changes and uses the authored
post-Core list. If all preferred categories are exhausted, a specialist pursues
the nearest living Defender. An unstarted geometry fixture may supply one explicit
Defender position; it is adapted into the same query, not another algorithm.
Ordinary Start uses the real multi-Defender records.

`enemy_targets`, `targets`, `runners` and `wave_runtime` exercise the live adapters,
stable ties, crossing/removed assignments, overlapping function categories,
reconstruction, post-Core fallback and rank independence. A controlled hunter
definition lives in `tests/fixtures/combat/hunter.tres`; it is not a shipped enemy
catalog choice. Existing arbitrary/corner/ring entry geometry is unchanged.
Death effects use the [combat contract](../combat/README.md); no enemy timer or
reward path bypasses it.
