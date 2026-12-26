# Menus

Open `game/main.tscn` to see the screen instances and Inspector bindings.
Scenes and their focus Resources live together by player flow:

| Folder | What to edit |
| --- | --- |
| [main/](main/) | Main menu and its side DEBUG entry |
| [solo/](solo/) | Setting, map, Defender and Configure Run screens; retained solo draft |
| [pause/](pause/) | Ordinary Pause/defeat screen, focus and Back policy |
| [buildings/](buildings/) | Live paid specialization choices, focus and semantic Back policy |
| [debug/](debug/) | DEBUG list and diagnostic Pause/defeat screen |
| [shared/](shared/) | Menu screen, action button, focus policy and shared Theme |

[entry_flow.gd](entry_flow.gd) coordinates the entry journey and adapts invoked
actions to the draft and run services. [menu_router.gd](menu_router.gd) owns named
routes and visited-screen history. Run construction remains in `game/main.gd`.

Common edits:

- Layout, button text or deletion: edit the owning `.tscn` only.
- Focus order: edit the focus `.tres` beside that screen.
- Shared appearance: edit [shared/menu_theme.tres](shared/menu_theme.tres).
- Building choice Back behavior: edit [buildings/building_flow.tres](buildings/building_flow.tres).
- Pause Back behavior: edit [pause/pause_flow.tres](pause/pause_flow.tres).
- Solo selection values: [solo/solo_draft.gd](solo/solo_draft.gd).

Static controls and generated catalog choices remain separate. Rendering and
focus never invoke action handlers. See the full
[UI authoring contract](../../../../implementation/UI-authoring.md).

`debug/` here contains menu presentation. Optional diagnostic scenarios live
separately in `game/debug/` and `game/playtests/` and can be removed independently
of ordinary startup.
