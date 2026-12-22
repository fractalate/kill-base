# UI authoring contract (KB-72)

Scenes own controls. Flows own the meaning of actions. A flow must not require
that a particular button exists, and a view model must not recreate deleted
controls. Authored buttons and generated catalog lists use separate paths.

## Common edits

All paths here are under `game/presentation/ui/menus/`.

| Change | Edit |
| --- | --- |
| Remove a button, change its label, move it into another Container | **Only the screen scene**, e.g. `pause_screen.tscn` |
| Change shared colors, fonts, spacing or focus appearance | `menu_theme.tres` |
| Change focus order or initial focus | `pause_focus.tres` or `launcher_focus.tres` |
| Add a local action | Add an ActionButton in the scene; handle its semantic name in `pause_flow.gd` |
| Change what Back does in Pause | `pause_flow.tres::back_action`: `resume` or `open_launcher` |
| Change a semantic action’s meaning | `pause_flow.gd::handle` or `menu_router.gd::ROUTES/DESTINATIONS` |
| Present domain state or call a domain operation | `run_menu.gd::_present/_execute` |
| Style generated map/scenario choices | `action_button.tscn`, inheriting the shared Theme |

**Deleting a button is one scene edit.** There is no exported button list to
maintain. Leave unused flow handlers or focus entries alone: missing controls
are skipped and focus falls back to an available action. Runtime state updates
targeting a missing control produce one warning per screen instance.

Pause now has **Resume**, **Choose map**, and an optional playtest action.
Defeat has **Choose map**. There is no Restart button or restart confirmation.
Choose map exits the current run, returns to the chooser and retains the map ID.
Choosing a map again starts a fresh run. Escape/B resumes from Pause by default.

## View boundary

`action_button.gd` exports `action: StringName` and a value-only `payload` and
emits `action_requested(action, payload)`. A scene author assigns that semantic
intent, e.g. `open_launcher`; the node’s name, parent and label are independent.

`menu_screen.gd` discovers existing ActionButton descendants, connects them once,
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
        &"scenario_action": {"visible": false},
    },
    "focus_context": &"pause",
    "hint": "Enter   Select      Esc   Back",
})
```

`action_states` can override `visible`, `enabled`, `label` and `payload`. Omit
`label` to use the authored scene text. Updates for absent controls are ignored
with a warning; they never generate a replacement button.

**Lists opt in separately.** Only list screens such as `launcher_screen.tscn`
assign `choices_container` and `choice_scene`. A `choices` array creates rows
with `action`, `label`, optional `payload` and `enabled`. Map rows come from
`Catalog.map_choices(setting_id)`, with stable map IDs in payloads. Lists do not
serve as a fallback for missing authored buttons. Replacing list rows immediately
disconnects and removes their old actions.

`focus_policy.gd` applies semantic order to existing visible/enabled controls,
retaining source order among repeated choices. Arrow/D-pad/stick and Tab focus
are independent of Container order. An absent preferred action falls back to
an available control. A specialized view can use a subclass of the focus policy.
For live label updates retain current focus rather than repeatedly resetting it.

## Flow and domain boundary

`menu_router.gd` maps screen-level actions to effects and commits destinations
only after the adapter succeeds. `pause_flow.gd` maps Pause/Back intent without
knowing which controls exist. Its authoring Resource is duplicated per menu.
`run_menu.gd::_execute` adapts the existing services; `main.gd::_new_run` validates
and resolves before replacing a run or entering the new scene.

Handlers run **only when an action is invoked**. Rendering, focus and diagnostics
never probe them. In `pause_flow.gd::handle`, return an effect name for navigation/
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
normal main/setup/results navigation; KB-86 owns real connection/local-party/lobby
screens. See [the migration handoff](KB-72-handoff.md). They do not need to inherit
this simple button-list view, but must preserve this boundary.

## Quick manual check

1. In `pause_screen.tscn`, move or rename a button, or delete Resume. Save **only
   that scene**. F5 → choose B → Escape: the edit is reflected, focus works, and
   a missing-control warning is harmless. Escape still resumes via the flow.
2. Change `menu_theme.tres` to restyle. Change `pause_focus.tres` separately to
   change focus. No gameplay or button-registration edits are required.
3. To test a different Back route, set `pause_flow.tres::back_action` to
   `open_launcher`. Escape/B now returns to the chooser. Choose B again, then A;
   verify the selected map. Restore your temporary edits after testing.

`tools/game-test ui_contract menu controls session` covers scene-only deletion,
saved rearrangement/theme/focus edits, changed Back, nonfatal warnings, repeated
opening/closing and exact authoritative traces using KB-41’s Fixture. Graphical
runs additionally check pixels/bounds/nonoverlap and optional `KB_UI_CAPTURE_DIR`
captures. All automated device events are simulated. The user accepted KB-72 on
2026-12-22; no specific physical-device testing was reported.
