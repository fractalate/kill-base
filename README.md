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
| Cycle normal, tall and padded Nao | F | LB / L1 |
| Toggle the window in the lower-left roof | V | RB / R1 |
| Start a contact encounter | H | D-pad up |
| Run the alley and detour | R | D-pad left |
| Swap runner art and replay routes | T | D-pad right |
| Restore the west barricade and replay a breach | B | D-pad down |
| Enter the lane test or cycle lanes | E | A / Cross |
| Advance one pixel in the lane test | Space | B / Circle |
| Reset the current approach | C | Right stick click |
| Toggle runner padding in the lane test | F | LB / L1 |

Release the right stick to keep aiming in the same direction. If your controller disconnects, reconnect and press A / Cross or use WASD to continue with the same Defender.

In solo P01, the test menu pauses the timer. At zero Core HP, runners hunt Nao. At zero Nao HP, select **Restart run** to restore all defenses, health and the original spawn sequence.

## P03 street tests

Walk down from spawn to pass behind the roof. Mint outlines mark solid ground footprints. The gold box and white dot show Nao’s footprint and feet. Aim toward a map edge or the partial building on the left and trigger a push to test collision. Open the test menu to **Restart run** with the same seed or **Select preset** to switch arenas.

- **Roof cover** — Only hidden parts of Nao turn mint. Look through the window and switch frames while aiming left and right. The padded frame looks identical to normal. The tall frame is a temporary stretch for testing.
- **Contact** — Stand still. The hidden runner turns coral and gets an exclamation mark before its single hit. The warning starts within 48 pixels between hitboxes on a clear approach. Adjust `WARNING_GAP` in [p01.gd](game/content/crosswalk/p01.gd). P01 uses the same cues.
- **Routes** — The gold path takes a 12-pixel runner through the 16-pixel gap. The pink path takes a 24-pixel runner around the shops. With outlines enabled, compare white footprints after swapping the art. Godot Output reports both paths and the deliberate rejection of the large runner at `blocked_alley`.
- **Breach** — Wait for the runner to break the west wall and cross its rubble. Repeat to restore the wall and check that the approach stops there again.

### Offscreen entry

Press **E** in P03 to cycle west, east, north, south and a blocked west approach. Each clear approach starts fully offscreen. Tap **Space** to step through 32 pixels. The white footprint can appear before the art. Toggle outlines with **G** for a clear view. From the south, the head appears before the feet. Switching padding should leave every visible pixel in place. The fifth approach reports a blocked entry because a shop projects across the lane. Choose another P03 test to leave entry mode.

P01 runs the same approach automatically from the west and east. The run event log records separate `spawn` and `first_visible` ticks. P03 also prints them in Godot Output.

## Sprite preview

Open [sprite_preview.tscn](game/tests/sprite_preview.tscn) in Godot and press **F6**. The atlas shows 16 frames at native size. The mint outline marks the ground footprint. The gold marker marks the anchor where the frame meets the ground.

- **G** toggles the 16-pixel grid, footprints and anchors.
- **M** mirrors Nao around her anchor.
- **B** tests the vertical barricade slot with the horizontal painting. Expect a size warning and a vertical fallback. Press **B** again to restore the preview.

Replace individual RGBA PNGs under [game/art/](game/art/) and rerun the preview. The [sprite catalog](game/scripts/sprite_catalog.gd) defines each frame’s dimensions and anchor offset independently of collision geometry. P01 and P03 draw the same frames as the preview, ordered by the bottom of each footprint.

The [game/](game/) directory contains the complete Godot project. The external design notes are optional.

## License

[MIT](LICENSE)
