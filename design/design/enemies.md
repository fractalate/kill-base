# Kill Base | Enemies

## Elites and bosses

Ordinary enemies, elites and bosses can use the same mechanics. Each encounter and enemy has its own behavior. The category alone determines neither the complexity nor the choice of mechanics. Any enemy can have multiple phases, and a boss can have just one.

A boss is an enemy included in a map's wave like any other. Maps can contain bosses or omit them. Stage victory follows the final-wave clear and survival rules in game_design/games/kill_base/design/waves.md.

**Phases and timing.** An enemy can change phases at HP thresholds and track how long it has been alive since spawning, independently of the map clock. If a hit crosses several HP thresholds, the enemy goes directly to the phase matching its remaining HP. Skipped phases never run their attacks or transitions. HP-based phases only advance as health falls. Healing cannot reverse a phase or cause a previously crossed threshold to trigger again. Enemies can use scripted sequences of attacks and behavior changes.

An elite is a stronger enemy type with its own design. It might look like a larger version of a familiar enemy or have a unique appearance. An individual elite can have distinct stats, attacks, behavior, mechanics and targeting priorities. Even a familiar-looking elite can give the team a different problem to solve.

When killed, an elite dies like any other enemy and may leave a corpse briefly.

The map and enemy design specify the elite’s XP and BP rewards. Loot can include guaranteed drops, random rolls or both in the same encounter. See Loot and pickups in game_design/games/kill_base/design/progression.md for collection and Luck rules.

Each elite’s Annihilation Damage percentage determines how hard the pickup hits it. See Loot and pickups in game_design/games/kill_base/design/progression.md.

## Enemy targeting

The aliens aim to destroy the Core. A typical enemy heads for the Core and attacks Defenders who get close. Each enemy type has its own targeting priorities or custom behavior suited to the setting and Defender roster.

- Some enemies hunt only Defenders.
- Some attack only buildings while eligible structures remain, even when a Defender stands beside them.
- Some prioritize a particular building type before pursuing other eligible targets.

When attacking Defenders is optional, proximity alone determines whether a Defender becomes a target. There is no aggro system. Dealing damage from a distance cannot draw an enemy away from the Core. Dedicated Defender hunters can seek out players without waiting for them to approach.

**Priority lists.** Each enemy type can use a different order. An enemy selects the nearest match in the first entry with an eligible target. A closer target in a lower priority entry does not take precedence. Entries can include the Core, any player, any building or a particular building type. Building categories can overlap. Categories reflect a building’s current functions. After each upgrade, the building immediately gains categories for new functions and loses any category it no longer qualifies for. A turret that gains a bonus ability while retaining its attack now matches both attacking and bonus building entries. An enemy looking for either category can target it.

**Specific targets.** A specific player or building entry points to one target chosen when the enemy spawns. For example, an enemy might pick a random building at spawn and pass closer buildings to reach it. If the assigned target is gone, skip that entry without rerolling it.

**Assigned hunters.** A level can call for enemies that each pursue a specific Defender. Every player gets one hunter so nobody is singled out. The assignment comes from the level, independent of proximity or damage dealt. The assignment happens at spawn. “Assigned player” and “any player” are separate entries in its priority list. If the assigned Defender is eliminated, the hunter moves to the next eligible priority. For example, a hunter could prioritize its assigned player, then the Core, then other buildings, then any surviving player.

Enemies always pursue a target. When a preferred target is missing or destroyed, each type follows its own priorities to find another.

**After Core loss**, some enemies hunt Defenders immediately. Others keep attacking surviving buildings or turn to them next. When no eligible buildings remain, even building specialists hunt Defenders without waiting for one to approach. The same rules apply to new arrivals.

---

## Open questions

- What tells players an enemy has changed phase? What determines the order of actions within a phase?
- If an upgrade removes a target category, does the attacker reconsider its target immediately?
- Does a difficulty override affect the number of assigned hunters?

## Ideas under consideration

A timer could trigger actions within a phase. Defensive buildings could have a separate targeting category.

## Potential playtests

### Skipping phases with a critical hit

Give an enemy phase thresholds at 75%, 50% and 25% HP. Drop it from 90% to 20% in one hit. It should enter its final phase immediately without triggering the 75% or 50% phase behaviors. Heal it to 80%, then drop it to 20% again. It should remain in the final phase throughout without replaying its entry behavior.

### A shielded alien in three phases

An ordinary alien advances on the Core behind a shield. When the shield breaks, it switches to aggressive melee attacks. When its HP drops below a threshold, it charges the nearest Defender and explodes.

Try giving the final charge a short fuse that starts when the charge begins. Spawn two aliens at different points in the wave and drive them into the last phase at different times. Check that each gets its own full countdown regardless of the map clock.

### Spotting an elite in a crowd

Send a larger elite alongside ordinary enemies of the same family. Have the ordinary enemies head for the Core while the elite prioritizes turrets and telegraphs a distinct attack. Can players pick it out, recognize what it threatens and respond before it hits?

### An elite with guaranteed and random rewards

Give an elite fixed XP and BP rewards, one guaranteed drop and a chance at a second drop. Repeat the encounter at the same difficulty. Check that the specified XP, BP and guaranteed drop appear every time, including when the extra roll succeeds. Try a map with a different reward setup for the same elite and check that its own rewards apply.

### A dangerous last hit

Have a melee Defender land the killing blow next to the Core. When the corpse starts ticking, walk out of the blast radius. A second Defender stays beside the corpse. At detonation, the Core and the Defender who stayed should take damage. Try with a slower melee Defender and check whether reacting promptly gives them time to escape.

Repeat with the melee Defender escaping across the corpse and another enemy walking onto it. Neither should be blocked. Leave that enemy in range at detonation. Compare two exploding enemy types, one whose blast hurts other enemies and one whose blast spares them. Both blasts should still damage nearby Defenders and buildings.

### Chain them splosions!

Line up three explosive enemies so each blast can kill the next one but the first cannot reach the third. Kill only the first. Check that each corpse completes its own countdown and explodes once. All three kills should produce their usual XP, BP and loot rolls exactly once. With two Defenders at 10 and 30 Luck, have the latter kill the first enemy. Check that the first roll uses 30 Luck and the next two use 20 each. Repeat with a middle enemy whose blast spares other enemies. Its explosion should leave the third alive.

### An upgrade attracts new enemies

Start with an ordinary turret closer to the enemy spawn than a bonus station. An enemy prioritizing bonus buildings should choose the station. Upgrade the turret to grant a bonus while retaining its attack. Spawn another enemy with the same priorities. It should now choose the closer turret. Check that enemies prioritizing attacking buildings still target it too.

Now specialize the turret into a bonus-only station. Place a second, ordinary turret farther away. A newly spawned enemy prioritizing attacking buildings should pass the converted station and head for the remaining turret. An enemy prioritizing bonus buildings should still recognize the converted station.

### One building, two priorities

Place a turret that grants a bonus near an enemy spawn point and a bonus-only building even closer. An enemy that prioritizes attacking buildings over bonus buildings should choose the turret. An enemy with the reverse order should choose the closer bonus building. Remove that building and check that both enemies can now target the turret through their respective first choices.

### A building chosen at spawn

Try the order specific building, attacking buildings, any building, any player. At spawn, randomly select a building. Test a case where the chosen building is farther away than two turrets. The enemy should pass both turrets to reach its assignment. Destroy the assigned building. The enemy should now target the nearer turret, even if a bonus building is closer still.

### One hunter per player

Try the encounter solo and with three players. Expect one hunter in solo and three distinct assignments in multiplayer. Have two Defenders cross paths and attack each other’s hunters. Each hunter should keep pursuing its assigned Defender. Give one hunter the order assigned player, Core, other buildings, any player. Eliminate its assigned Defender while the Core stands. The hunter should attack the Core, then a surviving building after the Core falls, then pursue a surviving player when no buildings remain. Repeat with the Core already gone and check that it skips straight to the building.

### Drawing attention by proximity

One Defender deals heavy damage from far away while a second steps close to a Core-bound enemy without attacking. Only the nearby Defender should draw its attention. Move both out of range and check that the enemy resumes heading for the Core. Repeat with a building-only enemy. Neither Defender should distract it.

### A crossover enemy loses its target

Suppose an enemy specializes in disabling generators. Friends select it on a map with no generator, or destroy its only target mid-wave. If it attacks only buildings, try having it switch to the Core or another surviving building. Check that the enemy stays active and the wave can finish in both cases.

### Two priorities after Core loss

Leave one turret standing when the Core falls. Try one enemy that switches from the Core to hunting Defenders and another that prioritizes any remaining building. The second should attack the turret even with a Defender nearby. Spawn another of each type and check the same priorities. Destroy the turret. Both building specialists should now pursue Defenders even from across the map.
