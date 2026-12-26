# KB-79 solo entry / KB-80 DEBUG handoff

Implemented and **user-accepted as a delivered slice on 2026-12-22**, including
the menu folder organization (“these all look pretty good to me. done!”). KB-79, KB-80 and parent
KB-36 remain open. This slice does not complete their combined acceptance.
KB-72/42/43/44 and KB-24 remain user-accepted. Both maps' scenes, definitions
and encounter Resources are unchanged.

## Menu folders

See the [folder index](../game/presentation/ui/menus/README.md). Scenes and focus
Resources are colocated in `main/`, `solo/`, `pause/` and `debug/`; reusable UI
pieces live in `shared/`. `entry_flow.gd` (previously `run_menu.gd`) and the router
remain at the menu root. This organization changes paths only and preserves UIDs,
scene contents and behavior.

## Current journey and owners

- `game/main.tscn` assigns authored screen references; `main.gd::_ready` validates
  content and discovers optional scenario scripts, then shows the main menu.
  No preview Run, Defender, physics world or input subscription is constructed.
- Single Player skips the sole setting, shows **both catalog maps**, then opens
  Defender selection with Configure Run and Start. `Catalog.setting_choices`,
  `map_choices` and `defender_choices` return detached eligible definitions.
  Additional settings/Defenders require no per-ID branching in the UI. Only
  genuinely single setting/map steps skip; the Defender screen also serves as
  the required final Start review when there is only one eligible Defender.
- `presentation/ui/menus/solo/solo_draft.gd` owns value-only setting/map/Defender/seed
  selections. `menu_router.gd` owns named routes and visited-screen history;
  `entry_flow.gd::_execute` adapts invoked actions to draft/run operations.
  Back preserves accepted values and retraces visited screens. Configure Run
  edits a separate seed copy: Apply commits it; Cancel/Escape/B discards that
  edit. The seed controls actual existing encounter RNG, not a simulated success.
- **Only Start** validates and resolves the ordinary draft into one authoritative
  RunConfig, before even instantiating `Run`. It is assigned before tree entry,
  retained by the controller/context and fixes map, solo mode, seed, eligible
  pools and selected Defender. Invalid selection/configuration stays on the
  current screen with feedback and creates no run.
- Pause offers Resume/Choose map; defeat offers Choose map. Return shuts down
  authority, clears controls and subscriptions, detaches the run, disconnects
  defeat and queues the old node for deletion. It restores the selection path
  with retained values; reselection waits for Start. There is no quick Restart.
- `shared/menu_screen.gd` retains semantic action/payload focus on refresh and selected
  catalog focus on entry. Static scene controls and generated Choices containers
  remain separate. Missing state/handler/effect wiring warns once per screen.
  Rendering, focus and diagnostics never invoke handlers.

Read [UI-authoring.md](UI-authoring.md) for exact independent scene, Theme,
focus and flow edit files. The old `launcher_screen.tscn`/`launcher_focus.tres`
prototype files are removed; `main/main_screen.tscn` owns the real entry controls.

## DEBUG migration (KB-80)

Side DEBUG is authored outside the main player panel and reachable by normal
focus navigation. `debug/debug_screen.tscn` lists optional modules from
`playtests/*/scenario.gd` and `debug/*/scenario.gd`. No static script dependency
from main requires either directory. Existing P01 Core-loss and all P03 geometry,
art/status, entry/spawn, contact, routing, combat, repair and turret shortcuts
remain within their original scenarios. Diagnostic Pause/defeat uses its own
`debug/debug_pause_screen.tscn`; ordinary Pause has no diagnostic button.

`game/debug/systems/scenario.gd` lazily uses KB-41's production-backed Fixture
builder for a seed-41 four-way arrival configuration. It is a visual adapter,
not a new simulation. Test-only CLI benchmarks/probes stay outside player routes.
Each debug run is discarded on DEBUG return. Launching it does not mutate solo
map, pick or settings. The next ordinary Start resolves a fresh curated config;
no scenario waves, flags, markers, BP or seed leak into it.

## Remaining dependencies / limits

| Owner | Still required |
| --- | --- |
| KB-54 | Shipped Rin and retained independent participants are user-accepted and Done. The ordinary catalog screen lists Nao/Rin; multi-actor launch stays in controlled DEBUG. See [KB-54 handoff](KB-54-handoff.md). |
| KB-69/70/71 | Difficulty execution, Stage victory, Endless/continuation and final outcomes. This Configure Run slice exposes the real repeatable seed only; Stage/difficulty 1 remain fixed. No nonfunctional difficulty/Endless toggle is offered. |
| KB-75, KB-70/71, KB-77 | Real results/stats/awards/rewards and post-results integration. Current defeat/abandon returns directly to selection. No fake results screen is added. |
| KB-78 | Real Store operations; Store stays unavailable. KB-76 is accepted/Done. Ordinary Options is user-accepted (2026-12-26); see the profile contract below. Solo run draft retention remains process-local. |
| KB-83/84/85/86 | Actual Multiplayer connection/local-party/lobby and network Start handoff. Main-menu Multiplayer is explicitly unavailable; no local multiplayer mock is offered. |
| KB-81/82 / KB-36 | Balanced systems content, complete two-map multiplayer/results/store/replay milestone and human/device validation. |

This preserves full ticket acceptance rather than silently weakening it. The
user requested a coherent solo slice and necessary DEBUG separation, not a claim
that every KB-79 or parent acceptance criterion is now satisfied.

## Reproduction

1. F5: Single Player → Giant Crosswalk B → Configure Run → Next seed → Cancel.
   Seed remains 1 and no run exists in Remote. Configure again, Next seed, Apply;
   seed becomes 2. Back to map/main and re-enter: B and seed 2 remain selected.
2. Choose B → Start. Escape pauses; Escape/B resumes. Choose map closes the old
   run and retains selections. Choose A → Start; repeat entry/exit and defeat
   return. Gameplay actor construction occurs only at Start.
3. From main, open side DEBUG. Launch P01, pause and Test Core loss; launch P03,
   try its entry/geometry/routing/repair/turret shortcuts. Return to DEBUG between
   runs. Launch Systems fixture, see four-way arrivals, return, then Single
   Player → B → Start. Verify curated B, retained solo seed and no debug overrides.
4. Delete/rearrange a static control only in its scene, edit Theme/focus separately,
   and repeat. Deleting Start leaves it absent without starting a run; optional
   state diagnostics warn once. Restore temporary authoring edits afterward.

## Verification

Final commands/results are recorded on [KB-79](../tickets/history/KB-79.md#verification)
and [KB-80](../tickets/history/KB-80.md#verification). `solo_entry` covers the new
journey, all cardinalities, invalid selection/config rejection, Configure Cancel/
Apply, simulated keyboard/pad, saved Start deletion/rearrangement, repeated
cleanup and every installed debug scenario followed by an ordinary run.
`ui_contract` keeps exact domain command/read-model/event comparisons to KB-41,
scene-only Pause deletion, saved Theme/focus/Back edits and handler noninvocation.
`session` retains both maps' actual spawn/reconstruction checks; P03 `menu`
checks its preserved simulated shortcuts through DEBUG. No physical input device,
network/two-client session or human editor validation is implied.


## Accepted scope and next work

The delivered solo-entry/DEBUG slice, basic Pause/Resume/return flow and menu
folder organization are user-accepted. The outstanding acceptance criteria and
ownership table above remain in force; KB-79/80/36 are not declared fully complete.
Richer in-run/pause presentation is KB-74, fed by KB-25 effective stats and KB-73
metrics. The KB-25/45/46/47 stat pipeline is now user-accepted and Done; see [its handoff](KB-25-handoff.md). Preserve the accepted menu flow and independent scene/Theme/focus/
semantic behavior boundary when integrating its read models.


## Stats integration update (2026-12-22)

The existing run read model now publishes effective stat/source, current-health,
loadout and weapon cadence/range data for KB-74. HUD maximum HP reads the same
stat-backed health state. No menu scene/Theme/focus/flow changes were needed.
Optional side DEBUG discovers the new Stats fixture; returning to ordinary Start
retains the accepted draft and creates clean stats. KB-79/80 broader integration
criteria and all acceptance above remain open/unchanged.


## Participant integration (KB-54/55)

Ordinary solo selection now includes shipped Rin with her own complete pack,
blue art and shared naginata. DEBUG discovers Nao/Rin and two-Nao controlled
lineups. Start-only resolution, both maps, retained draft transactions, menu
organization and scene/Theme/focus/semantic authoring are preserved. The HUD
reads retained participant HP/XP; removing the primary actor leaves its model
available and other Defenders running. See [current participant ownership and
verification](KB-54-handoff.md). KB-54 and its delivered adjacent KB-55 slice were user-accepted on 2026-12-22;
KB-54 is Done. This does not complete KB-55/28 or KB-79/80/36's remaining criteria.


## Status integration (KB-51, user-accepted and Done)

Optional DEBUG now discovers **Statuses / pickup + building stacking and gates**.
Its controlled Resources and the existing Stats DEBUG demonstrate the production
run-owned status service, with no parallel fixture timer. The legacy read model
adds detached `statuses` for future presentation. Start-only ordinary launch,
retained drafts, scene/Theme/focus/action organization and the accepted participant
slice are preserved. See [KB-51 handoff](KB-51-handoff.md) for reproduction,
actual checks and unchanged downstream ownership.


## Equipment DEBUG integration (KB-57, user-accepted and Done)

Side DEBUG discovers **Loadouts / acquire, upgrade and remove**. It demonstrates
production Wi-Fi/coffee and the starter upgrade path with independent Nao/Rin;
Stats DEBUG also uses the sole equipment owner for its preserved controlled gear.
Diagnostic actions resume before synchronous production commands, preserving
normal pause admission rules. Ordinary Start-only launch, retained draft values,
menu folders and independent scene/Theme/focus/flow authoring are unchanged.
See [KB-57 handoff](KB-57-handoff.md) for precise steps and actual checks.

## Ordinary Options addition — 2026-12-26

Main → Options is implemented and **user-accepted on 2026-12-26**. The application-owned
`main.tscn::DeviceProfile` opens one production store and applies the committed
window mode on startup and Save. Display name/fullscreen use a detached draft;
Cancel/Back discard edits. Validation/storage/recovery feedback is visible and
rejected profiles are preserved. Scenes, shared Theme, semantic focus and routes
retain separate owners. The DEBUG profile remains isolated. Future Store/rewards/
network consumers share `device_profile.store`; do not open a second writer.
Read [local-profiles.md](local-profiles.md#ordinary-options-kb-79) for the ownership,
field-to-consumer trace and failure/retry contract; actual verification is on KB-79.
This addition does not complete KB-79/36 or later Store/network/results integration.
