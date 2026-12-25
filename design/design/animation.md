# Kill Base | Animation

## Walking and independent attacks

A Defender faces the aim arrow and walks at full speed in any direction. The walk cycle continues while weapons attack. Each weapon has its own motion, visibility and timing. A sweep, airborne shuriken and spikes on the ground can all be visible at once.

The attack pattern determines what the player sees. A weapon can appear just for a swing, remain visible in orbit or leave an effect where it struck. See game_design/games/kill_base/design/weapons.md.

## Overlapping actions

| Event | What players see |
| --- | --- |
| Repair | The building shows repair activity while the Defender aims and attacks. |
| Damage | The Defender flashes briefly and remains visible. The flash grants no protection. |
| Awaiting revival | A fallen pose and floating icon mark the rescue opportunity. |
| Revival | The icon disappears and the Defender returns to play. |
| Permanent elimination | The Defender and icon disappear from the map. |
| Turret fire | The projectile shows the shot. |
| Core destruction | A destroyed sprite replaces the intact Core. |
| Loose pickups | Pickups sit still until collected. |

## Visibility

The part of a Defender hidden behind a building appears as a mint silhouette. Aim and immediate threats remain visible above cover. Each enemy attack determines whether it has a warning and what that warning looks like. See game_design/games/kill_base/design/combat.md.

---

## Open questions

- Which weapons stay visible between attacks? What signals windup, contact and recovery for each?
- Can players distinguish overlapping Defenders without losing sight of an incoming attack?

## Ideas under consideration

Player-colored facing arrows could distinguish two friends using the same Defender. If those arrows overlap, round numbers beside the arrows could help. Teammate weapon opacity controls depend on what players actually lose sight of during a crowded crossing.

Other possibilities include distinct backward steps, turns, idle breathing, selection poses and hit reactions. Building upgrades, rescues, status effects, automatic extra lives, turret fire, Core destruction and specific enemy encounters could have additional motion. The environment, menus, awards and spectator activities could also animate.

## Potential playtests

### Animated Crosswalk probes

- **Equal travel distance.** On clear ground, walk left for the same duration with the same input strength while aiming left, up and right in turn. Check that Nao covers the same distance each time and faces the arrow throughout.
- **Two Naos behind a roof.** Two Naos cross behind the same roof while aiming apart. Repeat with both facing the same way so one arrow can hide the other. Using the proposed player-colored arrows without wiggling to check, each player calls out their number, position and aim, then dodges an incoming shot. Repeat at the top edge and on a shared screen. Note when a marker overlaps another marker, leaves the screen or hides the warning.
- **Overlapping attacks.** Walk Nao across the street. Launch a fan of shuriken, start a naginata sweep while they are airborne and drop caltrops behind her mid-sweep. Watch for a skipped step, a cut-off sweep or disappearing projectiles. Stop walking. The shuriken should finish their flight and the spikes should remain visible while dangerous. Repeat with the three attacks starting together.
- **Weapon visibility.** Try a version of the naginata visible only during its swing, paired with a continuously visible orbiting weapon. Between swings, check that the naginata disappears while the orbit continues uninterrupted. Repeat while standing still.
- **Timing a sweep.** Compare Nao and Rin swinging the naginata. Place enemies at the start, middle and end of the arc and one just outside. For the proposed contact rule, expect hits in sweep order and no hit outside. Keep one enemy in contact for several frames. Verify it takes damage only once during that swing and can take damage again on the next swing. Compare the visible strike to damage at normal and increased Attack Speed. Check that a longer pose never extends reach or moves the feet through a foundation.
- **Repair under fire.** Start repairing, swing and take damage. Verify the Defender flashes briefly while the swing, aim and repair continue. Repeat while walking instead of repairing and check the flash leaves movement uninterrupted. Check that the repair animation appears on the building. Have a second Defender join the repair. Move the first away and verify the building still shows repair activity until the second stops or repairs finish.
- **Revival window.** Fall with no spare lives on the team. Check for a fallen pose and floating revival icon. Find a life and revive the Defender. Verify the icon disappears. Repeat with the Core falling or Keep Fighting starting before rescue. When the Core falls, verify its sprite changes to the destroyed version at zero HP. In both cases verify the fallen Defender and icon disappear from the map. Repeat with a Defender dying after revival ends. No body or icon should remain. Verify the connected player can still vote.
- **Lightning behind cover.** Arc signals its line of lightning. Check whether players can see the line behind a roof and tell where the strike will land.
- **Crowded crossing.** Repeat the two-Naos crossing with several weapons firing per player, status effects and pickups. Ask each player to identify their arrow and dodge an incoming shot. If they lose track, record what covered the arrow or shot and repeat with fewer effects to isolate the cause. Compare the original scene with one less effect at a time.
