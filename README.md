# Kill Base

Kill Base is a 2D base defense game built with Godot 4.8 stable and the Compatibility renderer. The P01 preset displays the Giant Crosswalk arena with a fixed seed and a run timer. Move Nao and aim the gold arrow independently. Green runners approach from the west and east, damage defenses and hurt Nao on contact. Nao sweeps her naginata automatically toward the aim arrow. Each surviving turret independently fires at the nearest runner it can see.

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
| Hold to repair or rebuild | E | RB / R1 |
| P03 repair test or reset | M | View / Select |
| Open test menu | Esc | Start / Options |
| Back to arena | Esc | B / Circle |
| P03 footprint outlines | G | X / Square |
| P03 push along aim | P | Y / Triangle |
| Cycle normal, tall and padded Nao | F | LB / L1 |
| Toggle the window in the lower-left roof | V | RB / R1 |
| Start a P03 combat encounter | K | Left stick click |
| Start a contact encounter | H | D-pad up |
| Run the alley and detour | R | D-pad left |
| Swap runner art and replay routes | T | D-pad right |
| P03 west barricade breach or reset | B | D-pad down |
| Send a passing runner in Breach or Turret | Space | B / Circle |
| Send a runner that targets reconstruction | N | A / Cross |
| P03 turret test outside lane entry | C | Right stick click |
| Enter the lane test or cycle lanes | E | A / Cross |
| Advance one pixel in the lane test | Space | B / Circle |
| Reset the current approach | C | Right stick click |
| Toggle runner padding in the lane test | F | LB / L1 |

Release the right stick to keep aiming in the same direction. If your controller disconnects, reconnect and press A / Cross or use WASD to continue with the same Defender.

## P01 three-minute playtest

Use **P01.14** and **seed 1042**. Connect a controller before F5 and use it through restart. Then stop, disconnect it and repeat with keyboard and mouse. The times below are landmarks on the arena clock. There is no forced timeout.

1. Choose **P01**. Find Nao below and left of the Core, the striped barricades and both turrets. Watch for the first shots and drops around 00:06.
2. Strafe below the west wall while aiming across the road. Reverse direction without turning the gold arrow. Around **00:33**, go up the west crosswalk through the cyan and gold drops just outside the wall. Aim for **at least 15 BP** and check XP separately. Collect extra drops on the east side if needed.
3. Go back below the west wall to the damaged barricade south of the Core. Stand still and hold **RB / R1** or **E** for about 1.2 seconds. Release at **54/72 HP**. Check that aiming and swings continue, 3 BP was spent and the HP stays put.
4. Stay south while the west rush hits **BREACH TEST** around **00:43–00:47**. Watch runners cross, then walk through the rubble from inside. Stop just outside the opening when the rebuild prompt appears. Hold for about five seconds with at least **12 BP**. Check the yellow bar, then try walking back through the solid wall. If you intercepted the rush and saved the wall, restart and give the runners room.
5. Return to the unfinished south barricade with some BP. Open **Start / Options** or **Esc**, choose **Test Core loss** and try repairing. Check that HP and BP stay put while attacks continue. Choose **Restart run** and check 00:00, full Core and Nao HP, zero rewards, the original walls and the same first arrivals.

Check that switching windows clears held movement and repair. On the controller pass, disconnect, reconnect and press **A / Cross** to rejoin. Report the build, seed, OS, Godot version, controller model, results for each input, first confusing moment and whether you could predict turret coverage.

## P01 combat

Wait about seven seconds for turret kills on both sides of the crossing. Walk toward the drops from above to take the cyan XP diamond first or from below for the gold BP square. Each runner leaves **5 personal XP** and **2 team BP** until collected. Within 33 pixels, the reward credits immediately and the pickup flies to Nao as she moves. Both counters start at zero. Spend BP on repairs. Level offers are outside this preset.

Strafe past runners while aiming into the group. Each swing can hit multiple enemies. Standing foundations block attacks. Roof overhangs and rubble allow attacks through. Walking into a crowd pushes runners aside at normal movement speed and still risks contact damage. [P01 tuning](game/content/crosswalk/p01.gd) controls weapon range, damage, cooldowns, pickup reach and rewards.

In solo P01, the test menu pauses the timer. At zero Core HP, runners hunt Nao. At zero Nao HP, select **Restart run** to restore all defenses, health and the original spawn sequence and clear drops and balances.

## P01 repairs and Core loss

The south barricade below the command vehicle starts at 36/72 HP. Collect BP, approach the wall and look for a gold outline around the nearest damaged structure. Stand still and hold **E** or **RB / R1**. The outline turns mint and the green health bar grows. Each 0.4-second increment costs 1 BP and restores up to 6 HP. Nao can aim, attack and take damage throughout. Moving, releasing the button or disconnecting stops spending and preserves completed repairs.

Let the west wall marked **BREACH TEST** fall. Hold the repair control beside or on the rubble. The yellow bar tracks reconstruction. A wall takes 12 BP from zero and a turret takes 16 BP if uninterrupted. Both sides can cross until the last increment. Runners damage partial buildings on contact even when pursuing something else. A runner that targets a rebuild stops in melee range and keeps striking. Both strikes use the same building damage cooldown. Empty rubble takes no damage. Completion pushes occupants clear without crush damage. Normal contact damage still applies. If every exit is blocked, clear the area before spending the final BP.

Choose **Test Core loss** in the P01 test menu to destroy the Core and resume play. Repairs and rebuilding stop, runners hunt Nao and surviving turrets keep firing. Restart to restore the Core.

## P03 street tests

Walk down from spawn to pass behind the roof. Mint outlines mark solid ground footprints. The gold box and white dot show Nao’s footprint and feet. Aim toward a map edge or the partial building on the left and trigger a push to test collision. Open the test menu to **Restart run** with the same seed or **Select preset** to switch arenas.

- **Roof cover** — Only hidden parts of Nao turn mint. Look through the window and switch frames while aiming left and right. The padded frame looks identical to normal. The tall frame is a temporary stretch for testing.
- **Repair** — Press M or View / Select to start beside the damaged south wall with 6 BP. E and RB / R1 now repair. Press F or LB to compare reach across Nao’s frames. Repeat M or View to reset, or choose another test with H or D-pad up to restore the entry and window bindings.
- **Combat** — Press K or click the left stick. Aim right behind the lower-left roof to sweep an approaching runner. Collect the drops. Cycle Nao’s frame with F or LB and repeat the encounter to compare reach. Each encounter resets rewards.
- **Contact** — Stand still. The hidden runner turns coral and gets an exclamation mark before its single hit. The warning starts within 48 pixels between hitboxes on a clear approach. Adjust `WARNING_GAP` in [p01.gd](game/content/crosswalk/p01.gd). P01 uses the same cues.
- **Routes** — The gold path takes a 12-pixel runner through the 16-pixel gap. The pink path takes a 24-pixel runner around the shops. With outlines enabled, compare white footprints after swapping the art. Godot Output reports both paths and the deliberate rejection of the large runner at `blocked_alley`.
- **Breach** — Press B or D-pad down to start with 24 BP. Attacks by Nao and the turrets are disabled in this crossing test. Let the runner break the west wall and cross the rubble. Hold E or RB to rebuild partway. Send another runner with Space or B / Circle and watch the yellow bar drop. Finish from inside the breach and check that Nao moves clear. Send another runner to check that the wall blocks it.
- **Turret** — Choose **Test turret rebuild** from the P03 test menu. Outside lane entry, press **C** or click the right stick to jump there directly. The west turret starts destroyed with a runner waiting in range. Aim right to leave the target alone. Rebuild and check that the turret only fires once full. Use H or D-pad up to return to the contact test.

### Compare targeting in Breach or Turret

Rebuild to at least 36 HP, release the button and aim left in the turret test. **Space / B** sends a runner across the site. **N / A** sends one that prioritizes reconstruction. Each command replaces the previous runner. Compare the yellow bar after a single passing strike and after several focused strikes. At zero HP the focused runner continues through the rubble.

Each enemy definition in [p01.gd](game/content/crosswalk/p01.gd) supplies ordered priorities. The first eligible rule wins and the nearest match wins within that rule. The P01 runner looks for nearby Nao, nearby rebuilds, then the Core. After Core loss it hunts Nao. Rank does not affect selection.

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

## Repository maintenance

From the repository root, use Python 3.10+ and a filesystem with symlink support. These tools use the standard library. They live outside the standalone Godot project.

- `tools/ticket list`, `tools/ticket next` and `tools/ticket search KB-10 --refs` inspect work and references. Use `tools/ticket validate` to check records and links. See [ticket commands and approval rules](.agents/skills/game-design-ticket/SKILL.md).
- `tools/game-test --clean` imports a temporary copy, launches the main scene headlessly and runs all SceneTree tests. `tools/game-test repairs rebuild` runs matching tests in place. Use `--list` to see names. Set `GODOT` or pass `--godot` for a custom executable. Otherwise the runner looks for godot or godot4 on PATH, then build/godot. Logs go under build/test-logs/.
- `python3 tools/test_tools.py` tests the commands in temporary workspaces.
- [Project index proposal and manual audit](implementation/project-index-proposal.md) maps common edits to scripts and focused tests.

## License

[MIT](LICENSE)
