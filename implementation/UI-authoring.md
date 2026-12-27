# UI authoring contract (KB-72)

Scenes own controls. Flows own the meaning of actions. A flow must not require
that a particular button exists, and a view model must not recreate deleted
controls. Authored buttons and generated catalog lists use separate paths.

## Common edits

All paths here are under `game/presentation/ui/menus/`. Screens and their focus
Resources are grouped by flow: `main/`, `solo/`, `pause/`, `buildings/`, `options/` and `debug/`. Reusable
controls, focus policy and Theme live in `shared/`; `entry_flow.gd` and
`menu_router.gd` coordinate the journey at the root. The
[menu folder index](../game/presentation/ui/menus/README.md) links to each owner.

The isolated local-profile DEBUG page uses `debug/profile_screen.tscn`,
`debug/profile_focus.tres` and `debug/profile_demo.gd`/`.tres`. Its storage and
fixture authoring contract is [local-profiles.md](local-profiles.md). It follows
the same scene/Theme/focus/semantic-action boundaries as the other screens.

| Change | Edit |
| --- | --- |
| Remove a button, change its label, move it into another Container | **Only the screen scene**, e.g. `pause/pause_screen.tscn` |
| Change shared colors, fonts, spacing or focus appearance | `shared/menu_theme.tres` |
| Change focus order or initial focus | The focus `.tres` beside the screen, e.g. `pause/pause_focus.tres` |
| Add a local action | Add an ActionButton in the scene; handle its semantic name in `pause/pause_flow.gd` |
| Change what Back does in Pause | `pause/pause_flow.tres::back_action`: `resume` or `open_launcher` |
| Change a semantic action’s meaning | `pause/pause_flow.gd::handle` or `menu_router.gd::ROUTES/visit/back/complete` |
| Present domain state or call a domain operation | `entry_flow.gd::_present/_execute` |
| Style generated map/scenario choices | `shared/action_button.tscn`; DEBUG inherits it through `debug/scenario_button.tscn` for compact row sizing |

**Deleting a button is one scene edit.** There is no exported button list to
maintain. Leave unused flow handlers or focus entries alone: missing controls
are skipped and focus falls back to an available action. Runtime state updates
targeting a missing control produce one warning per screen instance.

Pause has **Resume** and **Choose map**; defeat has **Choose map**. Diagnostic
controls exist only in `debug/debug_pause_screen.tscn`, entered through side DEBUG.
There is no Restart button or restart confirmation. Choose map shuts down and
releases the run, returns to selection and retains map, Defender and seed.
Choosing a map proceeds to Defender selection; only **Start** creates a run.
Escape/B resumes from Pause by default.

In a shared-screen run, Esc/Start opens the menu for the participant assigned to
that input device. The heading identifies that participant. Only their assigned
keyboard/mouse or controller can navigate, activate or close the menu; other
participants keep playing and cannot change its focus or input hints. A second
participant's menu shortcut leaves the current menu with its owner. Solo pause
still pauses the authority. The shared-screen menu leaves authority running.

`entry_flow.gd` retains the menu participant until resume, defeat or run release.
`RunController.local_participant_for_event` uses `LocalInput.owns_event`, the same
assignment check as gameplay. Input reaches run adapters before the entry flow
stops other participants' events from reaching Godot GUI focus/activation.
`set_menu_open(open, participant_id)` clears only the owner in multiplayer;
omitting the ID intentionally retains primary-seat behavior for programmatic
callers. Scenes, semantic actions and focus Resources keep their existing owners.
`tools/game-test local_menus` exercises this actual input/GUI route with a
keyboard and two simulated pads, including mouse clicks and ongoing gameplay.

Paid building specializations use the same scene/Theme/focus boundary under
`buildings/`; `building_flow.tres` owns semantic Back behavior. Their menu keeps
combat running even in solo, permits movement to dismiss, and queues the selected
path to the building domain service. Proximity, stationary position and paid-level
checks belong to that service. See the
[building contract](../game/gameplay/buildings/README.md#ui-and-reproduction).
Active building charge indicators are separate display-only scenes under
`game/presentation/ui/buildings/`. Edit `upgrade_indicator.tscn` for layout,
`upgrade_display.tscn::anchor_offset` for placement, and the shared Theme's
`UpgradeCharge*` variations for colors/fonts. They consume authoritative ticks;
there are no UI timers, actions or focus targets.
The DEBUG scenario list uses an authored two-column GridContainer so the expanded
list remains inside the viewport; its semantic focus order remains in its Resource.

## View boundary

`shared/action_button.gd` exports `action: StringName` and a value-only `payload` and
emits `action_requested(action, payload)`. A scene author assigns that semantic
intent, e.g. `open_launcher`; the node’s name, parent and label are independent.

`shared/menu_screen.gd` discovers existing ActionButton descendants, connects them once,
and retains their authored labels/visibility/payloads as presentation defaults.
Its root has explicit Inspector references to `heading`, `details`, `hint`,
`panel` and `focus_policy`. Moving buttons needs no registration or path edits.
Wrapping labels need a positive custom minimum width in Godot 4.8; Details/Hint
use 1 pixel so their Containers still determine actual width.

A controller calls `present(model)` with detached values. Static control state
is optional and addressed by action, never by node path:

```gdscript
screen.present({
    "heading": "Paused",
    "details": "BUILD 0.15 / SEED 1",
    "action_states": {
        &"resume": {"visible": true},
    },
    "focus_context": &"pause",
    "hint": "Enter   Select      Esc   Back",
})
```

`action_states` can override `visible`, `enabled`, `label` and `payload`. Omit
`label` to use the authored scene text. Updates for absent controls are ignored
with a warning; they never generate a replacement button.

**Lists opt in separately.** Only list screens such as `solo/map_screen.tscn`
assign `choices_container` and `choice_scene`. A `choices` array creates rows
with `action`, `label`, optional `payload` and `enabled`. Map rows come from
`Catalog.map_choices(setting_id)`, with stable map IDs in payloads. Lists do not
serve as a fallback for missing authored buttons. Replacing list rows immediately
disconnects and removes their old actions.

`shared/focus_policy.gd` applies semantic order to existing visible/enabled controls,
retaining source order among repeated choices. Arrow/D-pad/stick and Tab focus
are independent of Container order. An absent preferred action falls back to
an available control. A specialized view can use a subclass of the focus policy.
`shared/menu_screen.gd` retains the focused semantic action/payload across updates;
`selected_payload` focuses the retained catalog choice on entry. Neither invokes
handlers.

## Flow and domain boundary

`menu_router.gd` maps screen-level actions to effects and commits destinations
only after the adapter succeeds. `pause/pause_flow.gd` maps Pause/Back intent without
knowing which controls exist. Its authoring Resource is duplicated per menu.
`entry_flow.gd::_execute` adapts the existing services; `main.gd::_new_run` validates
and resolves before replacing a run or entering the new scene.

Handlers run **only when an action is invoked**. Rendering, focus and diagnostics
never probe them. In `pause/pause_flow.gd::handle`, return an effect name for navigation/
domain dispatch, return `&""` after handling a local action, and retain the
`&"unhandled"` fallback for unknown actions. For example:

```gdscript
&"example":
    print("Pressed")
    return &""
```

To expose that action, duplicate an existing ActionButton in the scene and set
its `action` to `example`. No view-model entry, button registry, handler list or
focus edit is needed; existing focus policy includes the new control. The print
runs on pressing it, never on opening or refreshing the menu.

Unknown **invoked** actions log a screen/action warning once per screen instance.
State updates targeting absent buttons also warn once and are ignored. Both
cases are nonfatal. Service rejection results remain authoritative.

Do not put combat, wallet, save or transport rules in a view or navigation
policy. Required domain confirmations (store reset, lobby capacity, early Start)
must survive changes to their presentation. Async owners must release service
subscriptions and ignore stale callbacks on unmount. The current controller
releases `run.defeat` on replacement; run teardown stops authority/input/services.

For a new page, author a Control scene, assign its display references and semantic
actions, connect its action signal once, then add its real handler/routes and
read-model presentation. No controller list of buttons is needed. KB-79 owns
normal main/setup and eventual results integration; KB-86 owns real connection/
local-party/lobby screens. See [the current solo handoff](KB-79-handoff.md). They do not need to inherit
this simple button-list view, but must preserve this boundary.

## Quick manual check

1. In `pause/pause_screen.tscn`, move or rename a button, or delete Resume. Save **only
   that scene**. F5 → Single Player → B → Start → Escape: the edit is reflected, focus works, and
   a missing-control warning is harmless. Escape still resumes via the flow.
2. Change `shared/menu_theme.tres` to restyle. Change `pause/pause_focus.tres` separately to
   change focus. No gameplay or button-registration edits are required.
3. To test a different Back route, set `pause/pause_flow.tres::back_action` to
   `open_launcher`. Escape/B now returns to the chooser. Choose B → Start, then return
   and choose A → Start; verify the selected map. Restore your temporary edits after testing.

`tools/game-test solo_entry ui_contract menu controls session` covers scene-only deletion,
saved rearrangement/theme/focus edits, changed Back, nonfatal warnings, repeated
opening/closing and exact authoritative traces using KB-41’s Fixture. Graphical
runs additionally check pixels/bounds/nonoverlap and optional `KB_UI_CAPTURE_DIR`
captures. All automated device events are simulated. The user accepted KB-72 on
2026-12-22; no specific physical-device testing was reported.


## Solo entry authoring (KB-79)

`main.tscn` assigns screen references explicitly in the Inspector. Static controls
and labels live in `main/main_screen.tscn`, `solo/setting_screen.tscn`, `solo/map_screen.tscn`,
`solo/defender_screen.tscn`, `solo/configure_screen.tscn`, `pause/pause_screen.tscn`,
`debug/debug_screen.tscn` and `debug/debug_pause_screen.tscn`. Each new entry screen has its
own `*_screen_focus.tres`; diagnostic Pause has `debug/debug_pause_focus.tres`.
`main/main_screen.tscn` places DEBUG outside the central player panel. Lists use a
separate Choices container so generated entries cannot replace static actions.
The superseded prototype launcher scene/focus Resource have been removed.

`menu_router.gd` owns valid named actions and visited-screen history;
`entry_flow.gd::_selection_destination/_execute` implement cardinality skips and
successful transitions. `solo/solo_draft.gd` owns selected stable IDs, seed and the run's fire-spread
modifier. Configure Run edits temporary copies of seed and the modifier; Apply
retains both, Back/Cancel discards both edits. The Advanced Options control is
an authored `toggle_fire_spread` ActionButton in `solo/configure_screen.tscn`;
its focus order and semantic route remain separate from its layout. Start freezes
the retained modifier in RunConfig; it is not a saved device preference. Browsing and returning to selection create no run. `main.gd::_new_run`
validates/resolves one ordinary RunConfig before run instantiation and tree entry.

Delete **Start** only in `solo/defender_screen.tscn`: repeated rendering leaves it
absent, emits one missing-state warning, and never starts gameplay. Configure
Run and Back still work. `solo_entry` saves/reloads this edit with rearranged
controls; `ui_contract` retains the independent Theme/focus/Back/handler checks.
The current seed control is functional; difficulty/Endless, results, Store
and Multiplayer dependencies remain explicit in the current handoff. Ordinary Options
now has its own authored screen; see below.


The user accepted the KB-79 solo-entry/DEBUG slice and menu folder organization
on 2026-12-22 (“these all look pretty good to me. done!”). Richer in-run/pause
presentation remains KB-74 with KB-25 stats and KB-73 metrics; that later work
must preserve this accepted authoring boundary.


KB-54 adds shipped Rin through existing catalog choices and optional two-actor
DEBUG scenarios without edits to menu scenes, Theme, focus or routes. HUD HP/XP
now use the detached primary participant model; other actor bars/labels and
swings use their own participant. See [KB-54 handoff](KB-54-handoff.md).

## Options authoring (KB-79)

`options/options_screen.tscn` owns the display-name LineEdit, labels and static
Fullscreen/Save/Retry loading/Cancel controls. Its `name_field` Inspector reference
is independent of the field's node name/parent. `options/options_focus.tres` orders
`display_name`, `toggle_fullscreen`, `save_options`, `reload_options`, `cancel`;
missing controls are skipped. Delete or reparent a button in the scene alone.
The shared Theme owns LineEdit styling as well as existing buttons.

`options/options_screen.gd` only adapts text/focus to semantic actions and detached
presentation. `options/name_field.gd` adds semantic `action` and eligibility for
the shared focus policy. `MenuScreen.focus_controls` is the extension point for
non-button fields; `all_buttons`/`button_for` retain their button-only meaning.
A text refresh keeps editing focus/caret; Enter advances along the authored order.
Routes and Cancel/Back semantics remain in `menu_router.gd`; `entry_flow.gd` owns
the draft and invokes the shared application profile owner. Domain persistence,
validation and window application never live in the scene/focus/view adapter.
See [local-profiles.md](local-profiles.md#ordinary-options-kb-79) for the complete
save/load/failure contract. `tools/game-test options_ui` tests this actual journey
and saved scene-only deletion/rearrangement plus independent Theme/focus edits.
