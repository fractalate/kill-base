# Kill Base

Kill Base is a 2D base defense game built with Godot 4.8 stable and the Compatibility renderer. The P01 preset displays the Giant Crosswalk arena with a fixed seed and a run timer. Move Nao and aim the gold arrow independently. Green runners approach from the west and east, damage defenses and hurt Nao on contact. Nao and the turrets cannot attack in this preset.

## Run locally

1. Open the standard Godot 4.8 stable editor.
2. In the Project Manager, import [game/project.godot](game/project.godot) and open the project.
3. Press **F5** to run. Choose **P01 / Giant Crosswalk** for waves or **P03 / Behind the buildings** for a quiet solo street. Press **F8** in the editor to stop.

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Move | WASD | Left stick |
| Aim | Mouse | Right stick |
| Navigate | ↑ / ↓ | D-pad or left stick |
| Select | Enter | A / Cross |
| Open test menu | Esc | Start / Options |
| Back to arena | Esc | B / Circle |
| P03 footprint outlines | G | X / Square |
| P03 push along aim | P | Y / Triangle |

Release the right stick to keep aiming in the same direction. If your controller disconnects, reconnect and press A / Cross or use WASD to continue with the same Defender.

In solo P01, the test menu pauses the timer. At zero Core HP, runners hunt Nao. At zero Nao HP, select **Restart run** to restore all defenses, health and the original spawn sequence.

In P03, walk down from spawn to pass behind the roof. Mint outlines mark solid ground footprints. The gold box and white dot show Nao’s footprint and feet. Aim toward a map edge or the partial building on the left and trigger a push to test collision. Open the test menu to **Restart run** with the same seed or **Select preset** to switch arenas.

## Sprite preview

Open [sprite_preview.tscn](game/tests/sprite_preview.tscn) in Godot and press **F6**. The atlas shows 16 frames at native size. The mint outline marks the ground footprint. The gold marker marks the anchor where the frame meets the ground.

- **G** toggles the 16-pixel grid, footprints and anchors.
- **M** mirrors Nao around her anchor.
- **B** tests the vertical barricade slot with the horizontal painting. Expect a size warning and a vertical fallback. Press **B** again to restore the preview.

Replace individual RGBA PNGs under [game/art/](game/art/) and rerun the preview. The [sprite catalog](game/scripts/sprite_catalog.gd) defines each frame’s dimensions and anchor offset independently of collision geometry. P01 and P03 draw the same frames as the preview, ordered by the bottom of each footprint.

The [game/](game/) directory contains the complete Godot project. The external design notes are optional.

## License

[MIT](LICENSE)
