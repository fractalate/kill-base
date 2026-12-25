# Kill Base | Maps and buildings

## Maps and building upgrades

Each map has a theme and its own way of playing. Maps can use any kind of building. The map fixes the layout and starting buildings. Every run on that map starts with the same buildings in the same places.

**Perspective.** The camera gives a fixed, axis-aligned three-quarter overhead view. Buildings show only their roof and front-facing wall, with horizontal and vertical edges.

**Ground footprints.** Each entity occupies a patch of ground that can span several tiles or part of one. Ground positions and hitboxes determine movement, targeting, contact damage, pickups, repairs and upgrades. Taller artwork changes none of these distances. A weapon can appear to fire from a Defender’s hands while following their ground-based aim.

Enemy size is individual. Two runners can need different routes and a boss can be smaller than a regular enemy. Each enemy needs room for its footprint at spawn and along its approach.

**Map edges.** Artwork can extend past the playable area. A Defender’s entire footprint stays inside the boundary, even when pushed. Nao’s head can disappear above the screen while her feet remain on the street. Enemies can start completely out of sight and walk in pixel by pixel. A statically placed building can straddle the edge with both its artwork and its foundation. The foundation still blocks movement and shots wherever they intersect it.

**Building collisions.** The foundations of standing buildings block Defenders, ground enemies and flying enemies regardless of ownership. Non-player buildings create natural choke points by funneling movement through the gaps between them.

**Upgrading during combat.** Only one Defender can upgrade a given building at a time. The player holds the upgrade button beside the building. The Defender stays still but can aim and attack as usual. Each building defines how long the button must be held for each upgrade level. The hold usually lasts just a few seconds. Taking damage alone does not interrupt the hold. Releasing the button or moving away from the building, including being knocked away, resets progress to zero. Whoever tries next must complete the full hold.

**Completion.** The team spends shared BP only when the upgrade finishes. Starting an upgrade reserves no BP. Competing upgrades resolve one at a time in finish order, even when they finish together. If an earlier upgrade or ongoing repairs leave too little BP, the later upgrade fails without spending anything or showing a specialization popup. Interrupted attempts cost nothing. If a level calls for a path choice, the building cannot advance again until someone chooses a path.

**Pending specialization.** The building gains its level as soon as the paid upgrade completes. The player who completed it immediately sees the path choices. If knockback takes them away, the menu closes but the building keeps its level and pending choice. That player can return, or another Defender at the building can choose the path. Neither needs to repeat the hold or spend BP again. Until a path is chosen, the building keeps functioning exactly as it did at the previous level.

**Building display.** Each building shows its level as a standalone number, such as 3. A separate indicator shows a pending choice or the active specialization.

**Specialization.** A building can offer multiple upgrade paths that change its role. Friends can try a different specialization next run on the same map. Each path defines what the building does at each level, so repeated uses stay predictable.

**Straightforward progression.** Each building defines its own upgrade options. A building can have a single path all the way to max level, or keep that straightforward path alongside specializations. Whether a branch choice is required depends on the building. Routine upgrades follow the current path without asking players to pick individual abilities.

## Building activities

**Passive buildings** work automatically. A turret, for example, fires on its own. Players can upgrade it even though it has no activity to perform.

**Interactive buildings** offer an activity. A Defender can hold a button for a period of time to produce a bonus. Completing the activity earns personal XP, with the usual extra XP for each teammate.

Each interactive building determines whether its bonus affects only the operator or the entire team, including the operator. XP sharing works the same either way.

## Working on the base

The map clock keeps running during building work. Players can take advantage of a lull or pull away mid-fight and trust teammates and automated defenses to hold the line. In solo play, that might mean leaving the base to defend itself for a few seconds.

**Incremental repairs.** Multiple Defenders can repair the same building simultaneously. The Defender stands still beside a damaged building and holds the repair button. The building shows the repair animation. The Defender can aim and attack normally. Damage alone does not interrupt repairs. Each increment restores HP and immediately spends shared BP. Releasing the button, moving away or being knocked away stops the repair and preserves the HP already restored. Repairs can spend BP while a teammate is holding the upgrade button. If the balance is too low when the upgrade finishes, it fails.

**Destroyed buildings.** At zero HP, a building stops blocking movement for both Defenders and enemies. A wall can create a chokepoint while standing. Once it falls, everyone can cross the breach throughout reconstruction. The wall blocks movement again only at full HP. When a rebuilt structure becomes solid, it pushes any overlapping Defenders and enemies out of its footprint. A displaced enemy can hit a Defender under the usual contact damage rules. The push itself deals no damage.

**Rebuilding.** While the Core stands, Defenders can rebuild a destroyed building in place using the same incremental BP repairs. The building stays passable and inactive until it reaches full HP, then resumes operation at its previous level with its chosen specialization intact. Enemies can target the building during reconstruction and damage the HP already restored. Teammates can clear a path and keep enemies back during reconstruction. Stopping work preserves any remaining HP so another Defender can finish the job.

**Solo store bonuses.** Building strength and repair effectiveness apply in solo play. See Store upgrades and prices in game_design/games/kill_base/design/progression.md for their effects on building HP, attacks, abilities and HP restored per BP during repairs and rebuilding.

## The base

The base gives the group a reason to work together. A powerful group can survive its loss. Settings and maps can change how the base works, including dependencies between structures.

| State | Consequences |
| --- | --- |
| Core intact | The team can repair, rebuild and upgrade base structures. Upgrade times vary by building and level. |
| Core destroyed | The run continues. All revivals, base repairs and upgrades stop, including maintenance of surviving outlying structures. Those structures remain in play. Enemies can still target those structures according to their priorities. |

Core loss alone does not decide defeat.

---

## Open questions

- How long do activities take and how long do their bonuses last?
- How much BP and time does each repair increment cost? Do ordinary repairs earn XP?
- Which effects depend on the Core? What happens to a generator when the Core falls?
- If a team can sacrifice the Core, how does it initiate that choice?
- Should the hot springs wave generator run automatically or require a player?
- How would a turret specialization change its role compared with ordinary upgrades?

## Ideas under consideration

**Deliberate sacrifice.** Letting the Core fall should sometimes be a smart gamble. A temporary Glory Mode surge could rescue the team from immediate danger. Enemy pressure keeps rising, and surviving long after the surge should take a powerful build, unusually lucky loot and excellent play. Extra points, faster leveling and item bonuses remain options.

A generator could power a mini-game such as a conveyor belt that delivers bonus items. A dice-based variant would still need predictable building effects. A change in appearance could distinguish each specialization. Activity bonuses could include speed, critical hits, damage, defense or a shield.

## Potential playtests

### At the edge of Giant Crosswalk

Walk a tall Defender against every edge. Can players track their feet when the top of the sprite leaves the screen? Let enemies enter from offscreen and check the route past a foundation that straddles the boundary.

### Holding the upgrade button under pressure

Stand beside a turret and hold the upgrade button while enemies approach from opposite sides. Aim left, then right. The Defender should stay in place, aimed weapons should follow the change, and automatic attacks should continue at their usual pace. Try another level of the same turret and a different building with distinct upgrade times. Each should finish after its own configured duration.

### Interrupting an upgrade

Try a three-second upgrade. Release the button after two seconds, then immediately try again. The upgrade should take three uninterrupted seconds from the restart. Repeat with a teammate taking over and check that they also need the full three seconds.

Repeat at a specialization level. Take a hit without moving and check that progress continues. Get knocked away just before completion. Progress should reset with no BP spent and no popup. Return and complete the full hold. Check that BP is deducted once and the player who finished sees the specialization choices. A routine upgrade should finish without that popup.

### Two Defenders at one turret

Have two friends repair the same damaged turret. Check that both can contribute and one can keep repairing when the other stops. Then have both start upgrading it together. Only one should get to perform the upgrade.

At a branch level, knock the upgrader away just after the choice appears. The turret should show its new level as a standalone number and a separate pending choice indicator. Check that it still fires exactly as before and no further upgrade can start. Have the other player choose a path without another hold or BP charge. Check that the selected specialization is visible, the pending indicator clears and the number stays the same. Try distinct appearances for two branches and ask a teammate to identify each from across the battlefield without inspecting the turret. Verify that the next upgrade is available if the chosen path has another level.

### Racing for the last BP

Start with 100 BP and two upgrades costing 75 BP each. Start the longer upgrade first and finish the shorter one first. Only the shorter upgrade should succeed, leaving 25 BP. The other building stays at its previous level. Repeat with simultaneous finishes and verify that both players see the same winner and balance.

### No chill

Schedule two overlapping waves. While the host is fighting, another player leaves the front to spend shared BP on an upgrade. Check that they can do so without a vote or host approval, that the next wave arrives on time and that automated defenses keep fighting. Repeat solo. Can the player find a moment to step away even when the map gives them no break?

### Cover me while I fix this

Enemies are pressing opposite sides of the base. An automated defense is close to failing. Can a friend across the map spot the damage and see who is moving to help without losing track of their own fight? Compare a fixed view with gentle scrolling during a crowded wave.

Start with 100 BP. One Defender starts a 75 BP upgrade while a friend repairs the damaged defense. Aim and fire during repairs. Take a hit without moving and verify repairs continue. Get knocked away after spending 30 BP and check that repairs and BP spending stop. The restored HP should remain, the balance should be 70 BP and the upgrade should fail without further payment. Repeat with only 25 BP spent on repairs. The upgrade should succeed and leave 0 BP.

### A breach in the wall

Use a wall to funnel enemies through a narrow gap. Destroy a section and check that both enemies and Defenders can cross the rubble instead of using the gap. Begin rebuilding while enemies are crossing. Verify that both sides can still cross one repair increment short of full HP. Finish the repair with the breach clear and check that both sides must use the gap again.

### Caught in the breach

Finish rebuilding a wall with a Defender in the breach, then repeat with an enemy there. Check that each is pushed clear without losing HP as the wall becomes solid. Place a Defender in the displaced enemy’s path and check that contact damage respects the enemy’s hit cooldown.

### Rebuilding a destroyed turret

With the Core intact, repair a destroyed level 3 turret with a specialization to one increment below full HP. Stop while enemies are in range. The turret should retain its restored HP but remain silent. Have a teammate complete the last increment. At full HP the turret should resume firing at level 3 with the same specialization. Let an enemy hit the turret midway through another rebuild. Verify that the hit reduces restored HP and the turret stays silent. Have a friend clear a path and hold off attackers while the repairer restores the lost HP and finishes the rebuild. Repeat with the Core falling before the last increment and check that rebuilding stops.

### Same map, different specialization

Play the same map twice. Check that the same turret starts in the same place with the same behavior. Try a rapid-fire path for crowds in one run and a slower, heavy-hitting path for bosses in the other. Does the team change where it sends Defenders when a crowd and a boss arrive together? On a third run, give the turret a straightforward path alongside those specializations. Check that players can take it to max level without changing its role or choosing individual abilities.

### Same building, new level

On a single map, use a shield station twice at the same level. Both uses should produce the same shield effect. Try a preset upgrade that changes a personal shield into a team shield. Every use at the new level should protect the team without asking the operator to pick an ability. Upgrade a nearby passive turret too. It should keep firing automatically without anyone holding a button to operate it.

### Working at a building

One Defender holds the button at a building until it produces a bonus while two friends fight. Try a building that shields only the operator, then one that shields the whole team. In the second case, even a friend across the map gets the shield. Check that XP works the same in both cases. For a 50 XP activity, the operator earns all 50 XP. The two friends split the extra 10 XP and receive 5 XP each. The activity generates no BP. When a friend kills an enemy beyond pickup range, no balance changes. A second friend collects the XP and gets the full amount. Both the operator and the friend who landed the kill receive their usual share. The team earns BP only when someone collects the BP drop.

### Behind the front line

One Defender spends most of several waves repairing buildings while a friend fights on the front line. Compare their levels after each wave, then have them swap jobs. Can the player who was repairing still hold the front line? Try different sharing percentages and watch for either player feeling they have to abandon repairs to keep up.

### The Core falls mid-wave

A damaged outlying structure is still standing when the Core breaks. The team finishes the wave, tries to repair the structure and tries to upgrade it. Both actions should be unavailable. The team can keep fighting. If a separate generator is intact, does the conveyor belt still deliver items?

### One hit from Glory Mode

This situation and the next explore the proposed Core sacrifice.

The team can save the Core but has enough personal power to survive without it. Compare the team's choice with no bonus, a score bonus and a combat bonus. Listen for why players choose to save or sacrifice the Core. Is sacrificing it an interesting gamble or the obvious move every time?

### When the surge wears off

Try the same sacrifice with an average build and again with exceptional loot. Can the surge save both groups from immediate danger? Once it fades, look for the stronger group to survive through coordinated play. If the surge alone carries either team indefinitely, the gamble has lost its cost.
