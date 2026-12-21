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
- **EntryLane** (`west_entry`, etc.): `lane`, center `position` outside the map,
  and inward unit `direction`. Enemies walk in gradually; their whole footprint
  and registered art must start offscreen. Current lanes are west/east/north/south.

Green rectangles show ground footprints, yellow dots show bottom-center art
anchors, orange arrows show entry directions, and the blue border shows bounds.
Artwork keeps its own size/registration; enlarging a foundation does not stretch
its picture or change actor reach. These guides appear only in the editor.
Keep ground transforms axis aligned with unit scale. Ordinary Node2D containers
may translate a group. There must be one Core and one DefenderSpawn. Scene-tree
order breaks placement targeting ties, so keep it stable when only moving nodes.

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

KB-43 owns the next step: inspectable encounter resources replacing `data.waves`
and the existing scheduling validation. Preserve this placement boundary and the
shared `navigation/entry_geometry.gd` validator. KB-44 will copy both the scene and
map-specific encounter resources under a second stable map ID; helper scripts and
shared actor/building definitions can be reused. The currently shipped scene is
still the original Crosswalk layout with its original schedule.

Run `tools/game-test map_authoring geometry runners rebuild entry content_catalog`
from the repository root. `map_authoring` saves/reloads a temporary edited scene,
checks exact ground geometry and independent physics worlds through KB-41's
`Fixture.map_configuration`, verifies placement-specific definitions, then checks
reconstruction, restart and actionable validation failures. It does not simulate
human mouse operations in the editor.
