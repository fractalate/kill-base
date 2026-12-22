# KB-72 implementation and migration handoff

Delivered 2026-12-21, corrected and **user-accepted/Done on 2026-12-22**
(“looks good. this is done!”), including the editor-label warning fix.
Subsequent solo-entry/DEBUG implementation: [KB-79-handoff.md](KB-79-handoff.md).
The prototype launch directions below are historical starting points.
Current menu files are grouped by flow; `run_menu.gd` is now `entry_flow.gd`.
Use the [menu folder index](../game/presentation/ui/menus/README.md) and current
[authoring guide](UI-authoring.md) for relocated paths.
Read [UI-authoring.md](UI-authoring.md) for the actual contract and exact edit files.
KB-42/43/44 and KB-24 remain accepted/Done; A/B authored content is unchanged.

## Actual seam

- `game/main.tscn` instances `launcher_screen.tscn` and `pause_screen.tscn` and
  wires exported screen/CanvasLayer/pause policy references.
- `menu_screen.gd::present` consumes detached display values, optional action states
  and a separate generated `choices` list; authored buttons are discovered from the scene.
  `action_button.gd` emits `action_requested(StringName, Dictionary)`.
- `menu_theme.tres` owns shared styling. `launcher_focus.tres`/`pause_focus.tres`
  own focus ordering and state-specific initial actions through `focus_policy.gd`.
- `menu_router.gd` owns named screen routes, with completion after command success.
  `pause_flow.gd`/`.tres` own Back policy independently of scene controls.
- `run_menu.gd::_present` builds read models, `_on_action` dispatches semantics,
  `_execute` adapts existing run operations. `main.gd::_new_run` validates/resolves
  before replacing or mounting a run. No gameplay rules moved to these files.

Paths without a prefix in that list are in `game/presentation/ui/menus/`.
The router is a small per-menu controller, not an autoload/framework. Other
features adopt the boundary and use their own explicit steps/states where needed.

## KB-79: normal entry and selection

Start with `main.gd::_ready/_new_run`, `run_menu.gd::_present/_execute`,
`menu_router.gd`, both screen scenes and `main.tscn` Inspector bindings. The
prototype still starts a selected catalog map/playtest immediately and constructs
a preview run. Replace that behavior with the real main entry, setting/map/
Defender selection, Configure Run/Start, visited-screen Back history and retained
solo draft values/results return. Do not treat this representative launcher as
completed player navigation. Keep optional scenarios functional until KB-80
moves them to side DEBUG. No placeholder production routes were added.

Use `Catalog.map_choices(setting_id)` for both A and B. Keep selected stable ID
in the draft; only Start resolves the authoritative RunConfig before tree entry.
Pause/defeat return to map selection, retaining the selected ID; choosing a map
again creates a fresh run. There is no menu Restart action. The
existing `selected_map_id` and detached command/read-model behavior are regression
anchors, not a second selection service. Join the Multiplayer route to KB-86's
screens in the same feature-owned router. KB-72's contract prerequisite is
implemented; remaining normal screen work stays on KB-79.

## KB-86: connection, local party and lobby

Use KB-79's entry router and this scene/action/view-model boundary. Build real
connection/browser/local-party/lobby screens with their own small flow controller
and focus Resource. Current focus supports one menu operator, including simulated
keyboard/pad device selection; it does not implement multiple independent local
participants, transport, a guest screen or two-client replication.

Bind to the actual KB-83/84/85 session/lobby operations and KB-76 preferences.
Render actual rejections; preserve failed endpoint/code drafts; clear subscriptions
and stale asynchronous callbacks on unmount/session replacement. Layout/Back
changes cannot release picks, clear Ready, leave a lobby or commit a Start except
through those services. Preserve the design's confirmation/cancel invariants.
Show catalog map names to hosts/guests and freeze the stable ID through the actual
Start contract. No network verification is claimed by KB-72.

## Remaining KB-34 / store owners

KB-74 migrates HUD/level-up/building views; KB-75 implements real Awards/Statistics
and result lifetimes; KB-78 implements store operations and mandatory domain
confirmations. They consume the same boundary, not the prototype pause's data or
policy. They do not need to inherit this simple button list. Their domain work
and KB-34 combined acceptance remain outstanding.

## Verification entry

`tools/game-test ui_contract menu controls session crosswalk_variants run_services system_fixtures`
uses KB-41's `tests/support/run_fixture.gd` to compare identical authoritative
commands/results/read models/events across saved layout/theme/focus changes and
scene-only control deletion, a changed Back route, nonfatal warnings and repeated
Cancel/open/map return/reselection/teardown.
`ui_contract` is outside optional `playtests/`. P03 `menu` retains optional scenario
and simulated keyboard/pad map selection/return/reselection coverage. Graphical runs of
`ui_contract`, `menu`, `render`, `entry` are separate from headless tests.
Exact final results/logs and pending human/device checks are on
[KB-72](../tickets/history/KB-72.md#verification). No physical-controller or
network/two-client test is implied.


## Authoring validation correction

The user’s deletion of Restart exposed a real contract failure: the exported
button array retained a null reference, and view-model rows could recreate a
removed control. That array is removed. Static buttons/labels exist only in the
scene; optional `action_states` update existing controls and never create them.
Only explicit list `choices` generate controls. Missing state targets and invoked
actions without handlers log once per screen instance, without crashing or
executing an unknown operation. Do not copy the earlier static `actions` array
API into KB-79/86. The guide is updated to the corrected API.


Diagnostics must never call a flow handler to discover whether it exists. The
user’s local print action exposed that mistake in a first correction; handler
probing is removed. Only invocation calls `handle`. `&""` means handled locally
with no domain/navigation effect; `&"unhandled"` is the unknown-action fallback.
The regression fixture counts handler activations across repeated menu renders
and button presses. A new local action needs only its scene control and actual
flow branch, not a separate handler registry or model row.
