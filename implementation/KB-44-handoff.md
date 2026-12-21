# KB-44: two Crosswalk maps and selection integration

KB-42/43 remain accepted. KB-44 and KB-24 are Done. On 2026-12-21 the user confirmed “editing different
maps looks good,” requested restoration of accidental A and temporary B edits,
and explicitly requested KB-44/KB-24 be marked Done. Their accepted authoring
scope is complete; the menu/network integration gaps below remain with the
named follow-up owners and are not claimed as tested.

Both maps are restored after that playtest: north walls `(616, 258)`, first Stage
groups tick 54/west/spacing 216, A counts 50/50 and B 75/75, continuation 60/90.
A exactly matches its original authored baseline; B retains its independent
editor-generated UIDs. Restoration passed 5/5 focused checks and a fresh
21/21 clean suite (`build/test-logs/tmpz_oks7dn`).

## Delivered content and boundary

`game/packs/settings/urban_japan/setting.tres.data.maps` registers, in order:

| ID | Name | Stage | Continuation |
| --- | --- | --- | --- |
| `map.giant_crosswalk` | Giant Crosswalk | 50 west + 50 east | 60 west |
| `map.giant_crosswalk_b` | Giant Crosswalk B | 75 west + 75 east | 90 west |

Directories `maps/giant_crosswalk/` and `maps/giant_crosswalk_b/` each own
`map.tres`, `map.tscn` and `encounters.tres`. Initial layout, Stage ticks 54/84,
spacing 216 and difficulty profiles match. These are ordinary base counts at
the same difficulty, not a difficulty alias. Counts remain provisional tuning;
KB-69 still owns difficulty execution/rounding and KB-70 continuation lifecycle.

B shares scripts (including A's ground painter `map.gd`) and reusable building/
actor definitions. Map-specific encounters/profiles and scenes are separate.
When cloning by code, explicitly duplicate the external `encounters` resource;
Godot's MapDefinition `duplicate(true)` alone can retain that reference. See
[authoring instructions](../game/gameplay/maps/README.md#two-independently-editable-crosswalks).

`MapDefinition.capture_layout` / `MapEncounters.capture` still compile to detached
values through Catalog's existing validator. No scene node or authoring Resource
enters RunConfig. Arbitrary EntryPoints/directions, value-frozen EntryProgram
paths/parameters, run-local program instances and zero-spacing rings retain their
KB-43 contract. No new validator or scheduler path was added.

## Next owners and integration gaps

- **KB-79:** consume `Catalog.map_choices(setting_id)` (ordered detached
  `{id, name}` dictionaries). Both shipped IDs are selectable in the existing
  prototype launcher; `main.gd::_new_run` resolves ordinary map selection before
  tree entry. Restart retains B and the legacy read model includes `map_id`.
  Replace prototype immediate-start/preset navigation with normal authored
  setting/map/Defender/Configure Run/Start/Back/results screens; retain map/pick/
  settings through results. Do not skip map selection now that two maps exist.
- **KB-86/85:** use the same catalog choices for host/lobby selection and show the
  chosen ID/name to guests. The local multiplayer RunConfig path accepts both
  IDs; there is no network lobby selection screen or guest integration yet.
  KB-44's content/API prerequisite is delivered before ticket closure; other
  prerequisites remain. No parallel menu router or transport was created.
- **KB-84:** serialize/replicate the selected stable ID and resolved Start
  values using the actual session contracts. **KB-82** owns combined two-map
  milestone integration/playtesting. Tests reconstruct RunConfig from a
  detached snapshot; no network round-trip or two-client check is claimed.
- **KB-69/70/71 and KB-79/82:** preserve the selected map and frozen schedule through real
  outcomes/results/continuation and replay. Current checks cover legacy read
  models, defeat/restart, and deterministic run reconstruction; full awards/
  results navigation and continuation execution remain later integration work.

## Verification and manual validation

`tools/game-test crosswalk_variants arbitrary_entries encounter_authoring map_authoring content_catalog session menu`
covers independent saved B placement/count/profile edits; two shipped IDs in
solo/multiplayer configurations at difficulties 1/2/8; frozen read models,
restart and exact seeded spawn replay; ordinary authority through both first
arrivals; and simultaneous rings against both shipped layouts. Full Stage
100/150 totals use production expiry/scheduler/world creation with diagnostic
time jumps and combat omitted, so survival cannot truncate the schedule. This
is spawn correctness evidence, not balance or full-stage survival evidence.
`arbitrary_entries` also retains arbitrary directions/runtime-state/pause/
reentrancy/teardown coverage. Menu checks simulate keyboard/controller input.

Final clean-suite and graphical results are recorded in
[KB-44 verification](../tickets/history/KB-44.md#verification).

For a short human check:

1. Open B's `map.tscn`, move `north_wall` to `(600.5, 258.25)`, save. Open B's
   `encounters.tres`, expand existing Stage element 0; set tick 60, count 3,
   spacing 30, approach north. Keep two Stage elements and final tick 84.
2. F5, choose **Giant Crosswalk B**. Confirm the wall moved and three north
   arrivals around 1, 1.5 and 2 seconds (art appears shortly after dispatch).
   Pause/restart; repeat. In Remote inspect `run.context.config.map_id` or the
   legacy read model: `map.giant_crosswalk_b`.
3. Select **Giant Crosswalk**. Its wall stays `(616, 258)` and its existing first
   encounter stays tick 54/count 50/spacing 216/west. Verify A's files too.
4. Restore B to wall `(616, 258)` and Stage element 0 tick 54/count 75/spacing
   216/west; save. Confirm B has 75/75 and A 50/50 in the Inspector. Full spawn
   totals are automated; no need to survive the full schedule manually.

Use keyboard and a real controller if available when repeating these checks.
The user has accepted the map-editing work and requested closure of KB-44 and
KB-24. Network/lobby/results-flow checks still await the owners above.


## KB-72 UI contract follow-up — 2026-12-21

The launcher/pause path now uses authored Control scenes, Containers, shared
Theme, semantic actions and explicit screen/within-screen controllers. See
[the actual contract and KB-79/86 migration](KB-72-handoff.md) and
[UI-authoring.md](UI-authoring.md). This preserves catalog choices, map identity,
restart and optional playtests; both authored maps stay unchanged. Normal
selection/Start/results and network screens still belong to the owners above.
KB-72 remains open awaiting user validation; KB-44/24 stay accepted/Done.


KB-72’s subsequent human authoring check exposed coupling in static button
registration/presentation; that contract is corrected in the linked guide.
Per the user’s updated preference, the current UI returns from Pause/defeat to
map selection with the selected ID retained, rather than offering quick Restart.
Selecting the same map creates a fresh run. This changes menu navigation only;
accepted A/B content and domain reconstruction behavior remain unchanged.
