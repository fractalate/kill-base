# UI authoring contract (KB-72)

This is the delivered contract for KB-34 and the menu owners KB-79/86/74/75/78.
The working example is the existing prototype launcher → selected map/playtest →
play → pause → restart confirmation/Cancel → play, plus defeat/restart. It is
not the full normal main menu, setup, lobby, store, HUD choices or results.
Those owners implement their real screens using this boundary.

## Files and ownership

All paths below are relative to `game/presentation/ui/menus/` unless stated.

| Edit | Actual file / surface |
| --- | --- |
| Launcher layout | `launcher_screen.tscn`: Control, CenterContainer, PanelContainer, VBoxContainer |
| Pause/confirmation/defeat layout | `pause_screen.tscn`: authored action buttons and Container hierarchy |
| Shared colors, fonts, spacing, focus appearance | `menu_theme.tres`: Theme, StyleBoxes, MenuHeading/MenuDetails/MenuHint variations |
| Repeated catalog choice appearance | `action_button.tscn`: minimum size, Button presentation; theme inherited from screen |
| Keyboard/pad/tab focus order and initial action | `launcher_focus.tres`, `pause_focus.tres`: `order`, `initial`, `initial_by_state` |
| Screen-to-screen routes | `menu_router.gd`: `ROUTES`, `DESTINATIONS`, `effect`, `complete` |
| Pause actions ↔ restart confirmation; Back/Cancel | `pause_flow.gd::handle`; `pause_flow.tres::confirm_restart` |
| Detached view models and run command adapter | `run_menu.gd::_present`, `_execute`, `_on_action` |
| Screen instances / Inspector references | `game/main.tscn`; launch validation and run replacement in `game/main.gd::_new_run` |

The flow controllers contain no control paths, styles, wallet/combat/save rules or
transport. The view (`menu_screen.gd`) contains no run/service reference. There is
no autoload/global router or generic navigation stack. Each feature owns a small
controller/table with explicit states and transitions; it can supply a subclass of
`focus_policy.gd` implementing `apply(buttons, preferred, state)`.

## View and action boundary

Use authored Control scenes and Containers. Assign the root `menu_screen.gd`
Inspector references `heading`, `details`, `hint`, `panel`, `buttons`,
`choices_container`, `choice_scene`, `focus_policy`. Godot serializes those local
node references; moving a control in the editor updates its reference. If writing
scene text, update those references explicitly. Controllers must not look up
`Center/Panel/...` paths. When using specialized views (tabs, lists, HUD), keep the
same separation and give the view explicit Inspector references to its controls;
a feature does not need to inherit the representative text/button screen.

Authored Buttons use `action_button.gd` with a semantic `action` and value-only
`payload`. They emit `action_requested(action: StringName, payload: Dictionary)`.
Changing a label, node name or parent never renames the action. Repeated choices
may share an action and distinguish stable IDs in payloads. No domain object or
scene node belongs in a payload. The example uses `launch_map` with
`{"map_id": "map.giant_crosswalk_b"}`, not an array index as map identity.

The feature controller calls `present(model, preferred_focus)` with detached
values. Example:

```gdscript
screen.present({
    "heading": "Restart run?",
    "details": "Current run progress will be lost.",
    "focus_context": &"confirm_restart",
    "actions": [
        {"action": &"confirm", "label": "Restart"},
        {"action": &"cancel", "label": "Cancel"},
    ],
    "hint": "Enter   Select      Esc   Back",
})
```

Each action row has `action`, `label`, optional `payload` and optional `enabled`.
Static authored buttons are matched by action; repeated choices instantiate
`choice_scene` in `choices_container`. Presentation copies payloads, hides absent
buttons and excludes hidden/disabled buttons from focus. Focus order uses semantic
actions and preserves source order among repeated choices. It wires arrows,
D-pad/stick and Tab/Shift-Tab, independent of layout order. `ui_accept` activates
a focused Button. The controller translates `ui_cancel`/`pause_menu` once and
marks that event handled, so Escape cannot both cancel a prompt and resume play.

Do not rebuild the view merely to change device hints. `present` chooses initial
focus; for frequent live read-model refreshes, retain the focused semantic
ID/payload or update labels in place. A full lobby may need a participant/device
focus policy (KB-86/54); the example demonstrates one menu focus owner and does
not implement independent local participants.

## Flow and domain boundary

`menu_router.gd` owns launcher/playing/pause/defeat routes. `_on_action` asks it for
an effect; `_execute` calls the existing domain boundary; `complete` changes the
screen after success. A rejection leaves the screen/run alive and presents the
reason. `pause_flow.gd` owns `actions` and `confirm_restart` inside the pause
screen. Its Resource is duplicated per menu instance, so mutable state never
leaks into another menu. Default policy:

| State / action | Result |
| --- | --- |
| playing / pause | Pause screen, actions state |
| pause actions / Restart | Confirmation, initially focus Cancel |
| confirmation / Escape, B or Cancel | Pause actions, restore Restart focus |
| confirmation / Confirm | Replace run, retain selected map/seed, resume |
| pause actions / Escape, B or Resume | Resume existing run |
| launcher or defeat / Back | Remain on that screen |
| defeat / Restart | Restart directly |

`pause_flow.tres::confirm_restart = false` changes Restart to an immediate
transition. This is a presentation policy for this example. Required domain
confirmation (store reset, lobby capacity change, early Start review) remains a
service concern: flow edits cannot bypass validation, commit a stale preview or
invent a successful result. Store/transport rules belong to their services.

Ordinary map choices come from `Catalog.map_choices(setting_id)`, in order.
`main.gd::_new_run` calls `configuration_errors` and `resolve` before discarding
the current run or entering the new scene. `selected_map_id` survives restart;
`RunConfig` and the legacy read model retain that ID. The existing preview run
and immediate-start prototype behavior remain as a migration starting point.
KB-79 replaces them with retained draft selections and only resolves/launches
on Start. Optional `playtests/` discovery remains in `main.gd::_ready`, with no
hard preload dependency. KB-80 owns relocating those routes to side DEBUG.

Connect view signals once on mounting; reopening changes values/state only.
The screen disconnects and removes generated choice buttons before replacing
them. Its signal forwarding ignores hidden screens. Node-owned connections die
with the screen; a controller subscribing to a longer-lived session/service must
disconnect on unmount. The example disconnects `run.defeat` before replacement
and on teardown. Removing the old run triggers its existing authoritative
shutdown, clock/scheduler stop, input cleanup and event-subscription release.
Async lobby/transport owners must also discard callbacks from an obsolete
session/operation; closing a page alone is not permission to mutate a domain.

## Move controls, change flow, add a page

1. In `pause_screen.tscn`, add an HBoxContainer beneath `Center/Panel/Content`.
   Move the Resume and Restart instances into it. Keep the root Inspector's
   `buttons` references to the same instances. Save. Their actions stay `resume`
   and `request_restart`; no run code changes.
2. Edit `menu_theme.tres`: e.g. Button font size 18 and the PanelContainer panel
   StyleBox background. Both screens inherit the shared style. Edit
   `pause_focus.tres` separately to set `initial_by_state.actions` to
   `request_restart` or reorder `order`.
3. Edit `pause_flow.tres`: uncheck `confirm_restart`. Restart now resumes a new
   run directly. To change where confirmation Cancel goes, edit the
   `confirm_restart`/`cancel` branch in `pause_flow.gd::handle` (e.g. return
   `&"resume"` instead of returning to actions). The domain adapter is unchanged.
4. For a new real page, author its Control scene and explicit references,
   instance it alongside the current screens, and connect its semantic action
   signal once. Add a named route/destination in that feature's router, present
   its read model, and bind its operations in the feature's domain adapter.
   Give its within-screen steps/tabs their own small controller and focus
   Resource. Route Back explicitly, retaining feature draft values separately
   from scene visibility. Do not create placeholder successes for missing services.

KB-79 owns the normal entry routes and visited-screen history; KB-86 integrates
connection/browser/local-party/lobby screens with that router rather than adding
a parallel global switch. Their [handoff](KB-72-handoff.md) records the concrete
migration points and remaining work.

## Verify and manually validate

`tools/game-test ui_contract menu controls session crosswalk_variants run_services system_fixtures`
checks the delivered path. `ui_contract` saves/reloads a rearranged scene, a
changed Theme and focus policy in a temporary directory, compares domain
commands/results/read models/events with KB-41's Fixture, changes Restart's
transition, cancels repeatedly by keyboard/pad, confirms/restarts, rejects an
unknown map, and checks connection cleanup. Graphical runs additionally check
panel pixels, bounds, overlap and optional captures via `KB_UI_CAPTURE_DIR`.
These input events are simulated; physical-device usability requires a human.

Short human check (Godot 4.8, seed 1):

1. F5, choose **Giant Crosswalk B**. Escape/Start opens Pause. Choose Restart;
   Cancel/Escape/B returns to Pause with Restart focused, still on B. Back again
   resumes. Confirm Restart and verify B restarts (Remote `run.context.config.map_id`
   is `map.giant_crosswalk_b`). Repeat opening/closing several times.
2. Make the scene/theme/focus edits in steps 1–2 above. F5 and repeat with keyboard
   and a physical controller. Check readable controls and every visible action
   reachable with arrows/D-pad/stick, Select and Back. Mouse activation also works.
3. Make the transition edit in step 3 above. Restart should now act immediately;
   map identity and fresh gameplay behavior stay the same. Restore `confirm_restart`
   to true, the focus policy and your scene/theme edits after testing.
4. Choose **Giant Crosswalk** and verify it still launches; if installed, select
   **P03** and exercise its pause action. Leave both maps' authored files alone.

Record actual devices and any failure before accepting KB-72. KB-34 stays open
until its other screens and combined integration are delivered and accepted.
