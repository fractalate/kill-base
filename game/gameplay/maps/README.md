# Editing maps in Godot

Open `res://packs/settings/urban_japan/maps/giant_crosswalk/map.tscn` in Godot 4.8's
2D editor. Its nodes are saved placements, not objects created by a layout script.
Select a node in the Scene tree, drag it or edit **Transform > Position**, then
save the scene and run the project with F5. Restart the run after changing content.

- **MapRoot** (`GiantCrosswalk`): `bounds` is the playable pixel rectangle starting
  at `(0, 0)`, and `tile` is the drawing grid size. Keep the root at the origin.
- **BuildingPlacement** (`north_wall`, `core`, etc.): `position` is the ground
  footprint's top-left, including fractional pixels. `placement_id` is stable and
  unique across buildings/foundations. `building` references a shared building
  `.tres`; choose a compatible `role` (`core`, `wall`, `turret`). The definition
  supplies size, HP, sprite and behavior parameters. `vertical` swaps ground width
  and height; use it for walls rather than rotating/scaling nodes.
- **Foundation** (`street_112_64`, etc.): static blocking ground. Set `size` to
  override its building's footprint; `(0, 0)` uses the shared size. It may straddle
  the map edge: the full rectangle still blocks movement, routing and shots.
- **DefenderSpawn**: top-left of the selected Defender's ground footprint.
- **EntryPoint** (`west_entry`, etc., `entry_point.gd`): arbitrary `entry_id`,
  center `position` outside the map, and `direction` toward the map. Any finite
  nonzero vector is accepted and normalized, including diagonals. Compass labels
  are sample IDs. Enemies walk in gradually; their whole footprint and registered
  art must start offscreen. Programmed entries need no scene point at all.

Green rectangles show ground footprints, yellow dots show bottom-center art
anchors, orange arrows show entry directions, and the blue border shows bounds.
Artwork keeps its own size/registration; enlarging a foundation does not stretch
its picture or change actor reach. These guides appear only in the editor.
Keep ground transforms axis aligned with unit scale. Ordinary Node2D containers
may translate a group. There must be one Core and one DefenderSpawn. Stable
placement IDs break targeting ties, so keep their identities when moving nodes.

Try moving `north_wall` from `(616, 258)` to `(600.5, 258.25)` and increasing
`street_112_64.size` to `(176, 152)`. Save, run, and inspect the moved collider and
art anchor and the narrower street. Undo both edits and save to restore Crosswalk.
These are authoring examples, not new shipped layout or tuning.

Godot configuration warnings report IDs, references, transforms and bounds.
Catalog pre-Start errors add the map/resource and property, check referenced IDs
and eligible content, reject blocked Defender spawns, and validate scheduled
approaches with the same geometry checks used by the live world. Include a new
building definition in the setting's eligible building pool before placing it.
Use an existing shared `.tres` or a new registered external `.tres` with a unique
ID; editing a shared resource changes all maps that reference that definition.

`map.tres` is a MapDefinition with stable ID, display metadata and a `scene`
PackedScene reference. Catalog instantiates that scene **outside the scene tree**,
captures `data.layout` (`bounds`, `tile`, `spawn`, ordered `placements`,
`foundations`, `entry`) and immediately frees the nodes. Layout entries contain
value rectangles and definition IDs only. The run's resolved configuration freezes
those values and definition records; gameplay never loads the scene again.
Collision, targeting, repairs/rebuilds and views use that same detached geometry.
Map nodes contain no combat, reward or store logic.

## Destroyed Core artwork (KB-22)

The Core building definition may set `data.destroyed` to a registered frame key.
The command-vehicle pack supplies a replaceable `art/core_wreck.svg` placeholder
and `buildings/core_wreck` frame (64×48). PNG and SVG source frames use the same
explicit dimensions and bottom-center registration. Vehicle details live only
with that definition. Another setting can select different artwork through its
own resource; omitting the field draws neutral debris.

World draws remains at the original footprint's bottom-center beneath actors.
Standing places CORE DOWN above the selected frame bounds, including an omitted
frame's debris bounds. HP/solidity, disabled maintenance and restart remain with
their existing owners. The renderer cannot change them. `core_wreck` validates
vehicle/alternate/omitted content at 1280×720 and 1920×1080, actual Nao/Runner
passage, repair shutdown and fresh-run restoration.

## Editing encounters

Select `giant_crosswalk/map.tres` in the FileSystem dock and expand **Encounters**,
or open its map-local `encounters.tres` directly. `MapEncounters.stage` and
`.continuation` are typed arrays of `MapEncounter` resources. Expand an element:

- `tick`: arrival time at 60 ticks/second; entries must be sorted, ties are allowed.
- `approach`: an arbitrary scene `EntryPoint.entry_id`, such as `west`,
  `corner_roof_gap` or any other label. With `entry_program`, this is only a
  diagnostic fallback label and requires no corresponding point.
- `enemy_id`: stable catalog ID, e.g. `enemy.runner`; the enemy must be eligible
  in the selected run. A boss uses the same entry fields and is optional.
- `count`: positive integer; `spacing`: nonnegative ticks, with **0** emitting
  the whole count simultaneously. Spawn attempt `n` is due at
  `tick + n * spacing`, starting with `n = 0`. Earlier enemies remain alive.
- `difficulty`: optional `EncounterDifficulty` resource with count, HP, XP and BP
  multiplier arrays. Index 0 describes difficulty count 1. Empty arrays mean no
  override; nonempty arrays must have equal lengths and positive finite values.
  Count multipliers apply to the encounter's base count, preserving map differences.
  Schedule executes these frozen profiles. Counts, HP and BP round up after
  six-decimal normalization; positive XP rounds to hundredths with minimum .01.
  Empty arrays multiply by 1; counts beyond the last authored bucket hold that
  bucket explicitly, without inventing an extrapolation curve. Unsupported numeric
  products fail preflight. Encounter difficulty does not alter BP prices; edit
  [the owning building Resource](../buildings/README.md#authoring-upgrades) for upgrade prices.
- `one_per_participant`: optional boolean, default false. When true, base count
  must be 1; runtime count is the actual starting lineup, ignoring count
  multipliers/escalation. Spawn assignments contain one distinct participant ID
  each. HP/XP/BP still use difficulty. Definitions select `assigned_defender` in
  their target priorities to pursue those assignments. Lost assignments skip
  without rerolling. A continuation needs an ordinary group for count growth.

`final_wave_tick` must match the latest Stage arrival. Multiple groups may share
that time. It describes the start of the final wave, even while earlier groups
are still dispatching. It never awards victory. With `stage_enabled`, both Stage
entries and a continuation sequence are required. Disabling Stage prevents a
Stage run from resolving; empty no-Stage content is useful for controlled fixtures.

Continuation ticks are relative to the continuation start. Its positive
`continuation_repeat_ticks` must exceed the last arrival tick, and
`continuation_count_growth` must be finite and greater than 1. These and difficulty
profiles are frozen, validated authoring data. Schedule executes initial groups
and repeated continuation with independent program instances and escalating
ordinary counts. Earlier groups keep dispatching/remaining alive during later
groups and cycles. KB-70 owns settled victory after all dispatched and
carried enemies die and a Defender survives, then starting continuation. Neither
an elapsed timestamp nor a boss label signals victory.

`Schedule.start_continuation(authority_tick)` is the explicit lifecycle port after
initial dispatch completes; KB-70/71 own when Stage calls it. Endless starts the
continuation schedule after initial dispatch completes, without waiting for a
clear. Cycle 0 uses the authored continuation count; later cycles multiply it by
`continuation_count_growth^cycle`. The scheduler never emits victory. Its
`read_model()` exposes base/effective counts, accepted/rejected attempts,
final-wave-start and initial-dispatch-complete separately. Rejected attempts stay
consumed and preserve provenance; there is no hidden retry queue. Disconnects
cannot rescale the frozen configuration, and generators receive effective counts
so rings still close. Pause/restart/program teardown use the existing authority
clock and run lifecycle.

Crosswalk Stage defaults are 50 west Runners at tick 54 and 50 east Runners at
tick 84, with spacing 216. These were restored after the successful three-north
Inspector validation, so KB-44 can compare B against the original A baseline. The two-player multipliers,
final-wave marker at 84 and repeating Keep Fighting example (60 west Runners,
relative tick 120, spacing 120, period 8000, count growth 1.25) are **provisional**,
not accepted balance. The scheduler executes them; settled win/vote/extraction
behavior remains KB-70/71.

For a short Inspector check, edit the **existing Stage element 0**. Keep the
Stage array size at **2**; expanding element 0 uses its small arrow, not **Add
Element**. Set tick **60**, count **3**, spacing **30**, approach **north**. Leave the
second element and `final_wave_tick = 84` unchanged. Save and restart with F5.
Select ordinary **Giant Crosswalk** (P01/P03 use controlled scenario schedules).
Three north arrivals are scheduled at 1, 1.5 and 2 seconds; east arrivals continue.
Art walks into view shortly after dispatch. Restore element 0 to tick **54**,
count **50**, spacing **216**, approach **west**, then save after checking.

The Remote run node's `events` array records exact
`[tick, "spawn", serial, approach_id, position]` attempts. To check an invalid approach,
change the first approach to `missing`, save and restart: pre-Start diagnostics name
the map ID, resource and `encounters.stage[0].approach`. Restore it afterward.

Entries are ordered by tick. Adding a third entry at tick 60 after the existing
tick 84 entry is invalid; edit the existing first entry for the check above. A
final-wave-marker error can accompany an unsorted sequence. For a deliberately
added encounter, place it in tick order and keep the marker at the latest arrival.

## Code editing and generated entries

`.tres` and `.tscn` are plain text; code and the Inspector edit the same authored
values. Tools can also instantiate/duplicate MapEncounters, set its exported
properties and save it with `ResourceSaver`. Save and restart to resolve new
content; live gameplay uses the frozen values from Start.

For a ring, set an encounter's `entry_program` to
`res://gameplay/spawning/programs/inward_ring.gd`, count to **32**, spacing to **0**.
This emits a full circle outside the map at the arrival tick, directed inward.
No named scene entries are needed. Optional `entry_parameters` are `radius`
(pixels; omitted means half the map diagonal plus 64), `phase` (radians) and
`rotation_per_tick` (radians per authority tick). A larger footprint/art may need
more radius. This is a reusable example, not new shipped Crosswalk tuning. The
three-north-enemy check is recorded in KB-43; Crosswalk defaults are restored.

Custom `.gd` programs extend `res://gameplay/spawning/entry_program.gd` and implement:

```gdscript
func sample(encounter: Dictionary, index: int, tick: int,
        rng: RandomNumberGenerator) -> Dictionary:
    var center := Rect2(world.Content.bounds).get_center()
    var angle := TAU * index / float(encounter.count)
    var start := center + Vector2.from_angle(angle) * 900.0
    return {"start": start, "direction": start.direction_to(center)}
```

Each encounter/run gets its own program instance and a bound live `world`.
`index` is the zero-based spawn attempt, `tick` the current authority tick; the
supplied RNG is the run's named `waves` stream. A program can vary origins/vectors
with time or live run state. Optional `id` labels diagnostics. Each enemy captures
its own direction at spawn, so later samples do not redirect earlier enemies.
`configuration_error(encounter)` optionally checks parameters before Start and
must work without a bound world. Shutdown releases the bound world.

Catalog freezes only the program script path and parameter values. It validates
the program type/schema before Start; arbitrary future outputs are checked at
**each runtime attempt**, never claimed to be predicted by preflight. Invalid
vectors, on-screen starts and blocked/unreachable approaches produce
`enemy_entry_rejected` events and `Schedule.rejected` records with the map,
resource/property, program and attempt. Attempts are consumed; retry policy
remains with KB-69. Static named approaches still receive geometry preflight.

The common geometry path supports arbitrary distant origins, full-footprint
ray entry and exact diagonal sweeps. Corner entrants temporarily ignore both
crossed map edges and restore them when fully inside. Foundations and structures
still block motion. Programs are paused with the authority clock, isolated per
run and released before world teardown; reentrant dispatch is rejected.

Catalog compiles these resources into value-only `data.encounters` with their
property/resource provenance. `data.waves` is a derived Stage view for the current
scheduler, not an authoring input; legacy authored `data.waves` is rejected.
`Catalog._validate_encounters/configuration_errors` owns pre-Start validation.
Both Stage and continuation approaches use the shared
`navigation/entry_geometry.gd`, including offscreen art/footprints and routing.
The live scheduler rechecks current geometry and preserves the run's `waves` RNG
stream. No Resource or scene node crosses into RunConfig.

## Two independently editable Crosswalks

| Map | Directory under `packs/settings/urban_japan/maps/` | Stable ID | Stage / continuation base counts |
| --- | --- | --- | --- |
| Giant Crosswalk (A) | `giant_crosswalk/` | `map.giant_crosswalk` | 50 west + 50 east / 60 west |
| Giant Crosswalk B | `giant_crosswalk_b/` | `map.giant_crosswalk_b` | 75 west + 75 east / 90 west |

Each directory owns `map.tscn`, `map.tres` and `encounters.tres`. Both layouts
initially match. Timing, spacing and provisional difficulty multipliers match;
B has strictly larger corresponding ordinary base counts. Difficulty execution
and continuation remain KB-69/70. These counts are initial content, not accepted
balance tuning. The A Inspector example above remains an example for A; choose
**Giant Crosswalk B** when checking B's files.

To edit B, open `giant_crosswalk_b/map.tscn` and move `north_wall`, or select
`giant_crosswalk_b/encounters.tres` and expand Stage element 0. Save and restart.
Edit the same fields in text/code or the Inspector. EntryPoints, EntryPrograms,
parameters and spacing 0 work identically in both maps; no cardinal-entry or
fixed-schedule special case was added. Shared scripts (including A's `map.gd`
ground painter) and actor/building definitions remain reusable. Encounter and
difficulty subresources belong to their map's encounter file.

For another copy, copy all three files, change the scene/encounter references in
the new MapDefinition, assign a new ID/name, remove copied top-level resource
UIDs, and register its ID in `setting.tres.data.maps`. When copying through code,
explicitly duplicate the external encounter resource too:

```gdscript
var copy = source_map.duplicate(true)
copy.encounters = source_map.encounters.duplicate(true)
```

Duplicate/save the PackedScene separately before editing placements. Duplicating
only a MapDefinition can retain its external encounter file. Share program
scripts; deep-copy encounter parameter values and difficulty subresources.

`Catalog.map_choices(setting_id)` returns detached ordered `{id, name}` values
for solo/lobby consumers. The current prototype launcher enumerates these maps,
resolves the selected ID before tree entry, and retains it on Restart. Normal
selection/Configure Run/Back/results navigation belongs to KB-79; network lobby
selection and guest replication belong to KB-86/82/84. A local multiplayer
RunConfig check is not evidence of a functional network lobby.

`tools/game-test crosswalk_variants session menu` checks both shipped maps,
save/reload of independent B placement/count/profile edits, frozen map IDs in
read models, restart and semantic replay. Full Stage totals use production
scheduler/world spawns with diagnostic jumps between arrival ticks and combat
omitted; they do not establish survival or balance. Separate ordinary authority
steps exercise both first arrivals. See the [follow-up handoff](../../../implementation/KB-44-handoff.md).

Run `tools/game-test arbitrary_entries encounter_authoring map_authoring geometry runners rebuild entry content_catalog`.
`encounter_authoring` saves/reloads temporary encounter and map resources, verifies
exact dispatch, pause/restart, frozen copies, optional bosses and pre-Start errors.
`map_authoring` saves/reloads temporary edited scenes and checks ground geometry,
building definitions and independent worlds. Both reuse KB-41's
`Fixture.map_configuration(scene, waves_or_encounters, overrides)`; its array
adapter remains available for controlled legacy fixtures. Empty arrays select
no-Stage/Endless test content unless the caller explicitly requests another type.
These checks do not simulate human mouse operations in the editor.

`arbitrary_entries` saves/reloads a ring resource, emits 32 simultaneous outside
origins, checks inward convergence and boundary restoration, accepts a diagonal
named point, exercises time-varying code, seeded replay, pause, two-run isolation,
live rejection and reentrant shutdown. On a graphical display it also compares
the diagonal entrant's clipped pixels with its registered art.
