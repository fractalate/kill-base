# Kill Base | Combat and revival

## Weapon damage

A single attack can deal several damage components. Each component scales separately and passes through its own defenses before the damage adds up. For example, a flaming sword’s physical slash scales with Power and is reduced by the target’s Armor. Its fire damage scales with Mind and is reduced by the target’s Resistance.

## Status effects

See game_design/games/kill_base/design/status.md for application, stacking, spread and effect-specific rules.

## Critical hits

Each weapon sets its own base critical hit chance, modified by the Defender’s Luck. Each attack gets one roll. The result applies to all damage components together. A single crit deals 100% extra damage (2× total). High critical hit chance can produce multiple crits on the same attack.

**Luck is independent of Defender level.** Gaining a level cannot dilute the benefit of existing Luck.

**Multi-crits stack additively.** Each full 100% guarantees one crit. The remainder gives the chance of one additional crit. Each crit adds another 100% of normal damage. At 150% chance, every attack deals at least 2× damage and half deal 3× on average. There is no fixed cap on crit tiers.

## Combat display

**Facing and movement.** A Defender faces the direction of their aim arrow. Movement is independent of facing. Walking sideways or backward carries no speed penalty.

When a Defender walks behind an upper floor, only the hidden part appears as a mint silhouette. Aim indicators, warnings and essential combat information remain visible. Markers identify hidden enemies that pose an immediate threat.

Ordinary enemies have no health bars to keep crowded waves readable. Elites and bosses show health bars.

Every player can always see all Defenders’ health bars. Each player sees their own XP bar across the top of the screen, with the team’s current BP total alongside it. The map timer stays visible. Core HP appears above the Core even at full health. A button opens personal stats for the current run.

The stats view shows current Defender stats, equipped weapons and gear with their levels, active buffs and debuffs, personal kills, self-revivals, rescues received from teammates and teammates revived. The view also shows running totals for damage dealt, damage taken, buildings repaired, BP spent and healing received.

Other buildings hide their health bar at full HP. Damaged operational buildings always show a green bar. During reconstruction, a yellow health bar appears until the building is fully restored. The level number and any pending specialization stay visible on the building independently of its health bar.

The number of banked personal upgrades appears both on the Defender and in the player’s XP bar. Pending building specializations appear on the buildings themselves.

For damage numbers each player can choose **All**, **Critical Hits Only** or **Off** locally without changing anyone else’s display. Critical Hits Only includes multi-crits.

## Enemy movement and contact damage

Flying enemies can overlap ground enemies. Two flying enemies block each other, as do two ground enemies. Both kinds are blocked by Defenders and solid buildings. Flying enemies deal contact damage to Defenders just like ground enemies.

Defenders push enemies aside by walking into them at normal Move Speed, regardless of crowd density. Even a tightly packed crowd cannot pin a Defender in place. Escaping requires no dash, dodge or separate push action. Pushing moves enemies out of the way and grants no extra protection from contact damage.

Enemies deal contact damage even while targeting a building. Some also have their own attacks, such as firing a projectile. These attacks belong to the enemy and need no equipped weapon.

**Repeat hits.** Each enemy type defines both the damage per contact hit and the interval between hits. These can vary independently. After damaging a Defender by touch, that enemy must wait before dealing contact damage to that Defender again. Other enemies can damage the same Defender immediately, even at the same instant. Ordinary hits grant no general invincibility.

**Damage feedback.** A brief flash leaves the Defender fully visible. Movement, aim, attacks and repairs continue. Other hits can still land.

**Projectiles and contact.** Contact damage and projectile damage from the same enemy are independent. Both deal damage if they hit together. The contact cooldown applies only to repeat contact.

## Enemy attacks and cover

**Ranged projectiles.** A Defender can step into the path of an incoming projectile and take the hit for the Core or another building. A Defender can also take cover behind a solid building and let it intercept the shot. Shots collide with ground hitboxes. A shot crossing only the visible roof continues behind it. A shot crossing the solid foundation hits the building.

**Telegraphing.** Each enemy’s design determines whether and how each attack is telegraphed. Being a boss or elite implies no default warning. Both projectiles and area attacks can show a warning before they hit. A projectile can signal its path and still be intercepted.

**Area attacks.** When an attack hits its entire area, every Defender and building inside is hit. Standing in front of the Core cannot shield it from that attack, and hiding behind a wall only helps if the Defender is outside the affected area.

**Death explosions.** Some enemies explode after death. The corpse stops blocking movement immediately on death. Defenders and enemies can cross it before detonation. The blast damages every Defender and building in range, including the Core. Whether an enemy’s explosions also hurt other enemies depends on the enemy type. Enemies killed by a blast trigger their usual death effects. Each explosive casualty follows its own detonation timing and damage rules, allowing explosions to chain through a crowd.

## Death and revival

A Defender dies immediately at zero HP. There is no downed state.

A Defender who dies without a spare life stays dead until rescued. A teammate can go to where they died and give up one of their own extra lives to revive them. That life can come from treasure found after the death. This gives the team a reason to risk a rescue and works as insurance in solo play too.

**Revival cue.** A fallen pose and floating icon mark a Defender awaiting revival. The icon stays visible even if teammates still need to find a spare life. It disappears on revival or when revival becomes impossible.

**While dead**, Defenders still receive shared XP, including the full share from magnets. They level up and bank upgrade choices as usual. All banked choices, including any saved before death, remain unavailable until revival.

**Revival ends when the Core falls or Keep Fighting begins, whichever happens first.** Either event disables automatic use of extra lives and teammate revivals for the rest of the run. Death is then permanent, even with spare lives. Treasure stops granting extra lives. Permanently eliminated Defenders disappear from the map immediately, including anyone already awaiting revival. Their players remain round participants. The Core visibly changes to its destroyed state when it falls.

See Winning and being overrun in game_design/games/kill_base/design/waves.md for defeat when nobody is alive and revival is impossible, and for a loss when the final enemy kill coincides with a team wipe.

---

## Open questions

- Can Luck give a weapon with zero base critical chance a critical hit?
- Where does boss health appear? Can an enemy push a Defender back?
- What contact interval suits each enemy?
- Which sources grant spare lives and how long does protection last after an automatic revival?

## Ideas under consideration

### Critical chance

One option multiplies the weapon’s base chance by an extra 1% per point of Luck. At 20 Luck, 10% becomes 12% and 90% becomes 108%. This example applies only to critical hits.

### Damage feedback

Critical Hits Only is the preferred default. A visibly ticking corpse before an explosion could give melee players time to escape.

### Extra lives

While revival is available, treasure can award a personal extra life even when everyone is alive. On death, a Defender automatically spends one available life to return with low HP and a period of revival invincibility.

## Potential playtests

### Reading a building from across the map

Watch a full-health turret from a distance. Its level should be visible without an HP bar. Damage it and check for a green bar. Destroy it and rebuild it to the same partial HP. The bar should now be yellow. At full HP the bar disappears and the level remains. Core HP stays visible above the Core throughout.

### Tracking the team during a boss fight

Give two players different XP totals. During a boss fight, verify both can always see both Defenders’ health bars and the boss’s health bar. Each should see their own XP across the top alongside the same BP balance. Bank two personal upgrades and verify that both the Defender and their XP bar show two. Spend one and check that both counts drop to one while a nearby building’s pending specialization indicator stays in place. Spend BP on repairs and check that both displays update. Open stats on one player’s screen and check that player health bars stay visible.

### Three views of the same fight

Put an elite in a crowd of ordinary enemies. Have the first player choose All, the second keep the proposed default of Critical Hits Only and the third choose Off. Compare a normal hit, a crit and a multi-crit. The first player should see all three numbers, the second only the two critical hits and the third none. All three should see the elite’s health bar and no bars over ordinary enemies.

### A flaming sword against two defenses

Compare identical noncritical hits with a flaming sword. Raise only the target’s Armor and check that the slash weakens while the fire damage stays the same. Restore the original Armor and raise only Resistance. Only the fire damage should fall. With defenses held steady, raising Power should strengthen only the slash and raising Mind only the fire.

### One crit roll for a mixed attack

Use a flaming sword that normally deals 30 physical and 10 fire damage against an undefended target. A single crit should deal 60 physical and 20 fire. Neither component can crit alone. A 150% crit chance should yield either 80 or 120 total damage with equal probability, and 200% should always yield 120.

### Taking a hit for the Core

Wait for a projectile warning, then step into the indicated path to intercept the shot aimed at the Core. Only the Defender should take that hit. Switch places so the Core intercepts a shot aimed at the Defender. Then telegraph an area attack covering both. Both should be hit regardless of who stands in front. Repeat with the Defender stepping outside the marked area before impact. Only the Core should be hit.

### Holding a narrow gap

Leave a gap one enemy wide between two buildings. Send several ground enemies through it toward the Core. A Defender steps into the gap. The front enemy should stop at the Defender and deal contact damage. Those behind it cannot push through the front enemy, the Defender or either building. Check that a ranged attack hitting a Defender outside contact range also deals damage.

Send two flying enemies over the ground queue. They can overlap the ground enemies but must block each other. The first flyer should stop at the Defender and deal contact damage. Solid buildings should also block it. Compare how long the Defender can hold the gap with different intervals between contact hits.

### Ice Shield escape

Try the proposed Ice Shield from game_design/games/kill_base/design/progression.md. Surround a Defender wearing it. Let an enemy land a contact hit and check that the Defender loses the usual HP before the shield activates automatically. Repeat with a ranged hit. Can the Defender push through the frozen enemies before they thaw? Check that enemies outside the radius keep attacking and that the Defender remains vulnerable to them.

### Walking out of a crowd

Surround a Defender in open ground with several rows of enemies. Have the Defender walk toward safety before any enemies die. Compare travel time over the same distance with and without the crowd. A surviving Defender should take the same time, pushing enemies aside without passing through them or needing another input. Check that contact damage continues under the usual timing rules. A healthy Defender might make it out while an injured one dies on the way.

### One enemy versus a crowd

Keep a Defender with plenty of HP in contact with one enemy. Check that only one hit lands until that enemy’s contact interval elapses. Add a second enemy during the flash. Its hit lands immediately. Repeat with both touching for the first time together and verify both hits count. The Defender stays fully visible throughout.

Repeat with a projectile from the second enemy arriving as the first touches the Defender. Both hits count. Then have the shooter itself make contact as its projectile lands. Both hits still count. While contact is on cooldown, land another projectile from that shooter. Verify the projectile deals damage and continued contact adds no extra hit.

Repeat with two enemy types set to the same contact interval but different damage per hit. Use the same Defender and defenses. Compare HP lost on the first hit and verify the next hits land after the same delay.

### A medic without spare lives

Try the proposed medic from game_design/games/kill_base/design/defenders.md. With the Core intact, have the medic reach a fallen teammate twice in one wave without any spare lives. Under the proposed ability, both rescues should work. Repeat after Core loss and separately during Keep Fighting with the Core intact. Neither rescue should work, even if the medic carries a spare life.

### A spare life in the crowd

Find a life in treasure while everyone is alive. Die in a crowd. Check that one life is consumed automatically and the Defender returns with low HP. Can they use the extended invincibility to walk clear before taking another hit?

### Going back for a friend

Under the proposed treasure rule, a Defender dies without a spare life. A teammate finds one in treasure later. Opening the treasure should give the finder a life. Have them fight back to the fallen friend and give it up to revive them. Check that only one life is spent and the donor now risks dying without a spare. Can the returning player find a safe moment to spend their banked upgrades?

### Banking upgrades while dead

Die with one unspent choice. Have friends collect ordinary XP and use a magnet. Check that the dead Defender receives the usual partial share and the full magnet share. Earn two levels this way. All three choices should remain banked and unavailable until revival. After revival, check that all three can be spent normally.

### No more revivals

Try two runs with spare lives on hand. In one, lose the Core during an ordinary wave. In the other, clear the stage with the Core intact and let Keep Fighting activity begin while the continuation vote is still open. In each run, check that treasure now excludes extra lives and still awards other eligible items. Then let a Defender with a spare life die. Check that they stay dead even when a teammate carrying another life reaches them.
