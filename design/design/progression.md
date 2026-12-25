# Kill Base | Progression and pickups

## Between runs

**Offline solo.** Online play is for multiplayer only. Single Player works entirely offline, from launch through run completion, earning Gems, buying upgrades and loading the next run. Progress stays on the device and requires no connection to the game server.

**Multiplayer.** Everyone starts on equal footing regardless of past play. The selected scenario sets the same roster, weapon and gear options for all players. Defenders still have their individual strengths and weaknesses.

**Solo progression.** Solo play is a tough, semi-roguelike experience. Getting demolished is expected. Players with few store purchases die often and are unlikely to finish a stage. Even a failed run helps fund the next upgrade. With the store fully upgraded, good play and rolls that are not terrible, the balance target is roughly a 90% chance of winning a stage. This is a tuning target, not a measured win rate. Keep Fighting extends the same run, so the final score and awards wait until play ends.

**Solo store.** Players open the store from the main menu and spend Gems on persistent upgrades between runs. These upgrades apply to every Defender in solo play. Store bonuses never carry into multiplayer. Override Player Count changes difficulty without changing whether solo upgrades apply.

**Local Gems.** Gems accrue on the player’s device during both solo and multiplayer play. No account is required. Losing, abandoning or disconnecting leaves earned Gems intact.

**Completion bonus.** At victory each participant receives the extra Gems once, including eliminated teammates still in the session. A player who disconnected before the win misses the bonus, even if they returned to watch. A disconnect after victory cannot undo the payment. The awards phase shows what players earned without paying it again.

**Shared-screen guests.** Local co-op is multiplayer, even when everyone shares one computer. Solo store bonuses stay off for everyone. Each eligible player earns Gems from their own score. All local awards go to the same save. Guests need no separate profiles or Gem balances. Each person still picks a Defender and progresses independently during the run.

### Store upgrades and prices

The starting catalog includes maximum HP, Recovery, Armor, Resistance, Power, Mind, Attack Speed, Move Speed, Reach, Luck and extra starting lives. Their stat meanings are in Stats and earnables. Other starting categories are XP gain, starting BP, building strength and repair effectiveness.

- **XP gain** increases all XP earned, including ordinary pickups, magnets, building activities and the fully upgraded build's XP fallback.
- **Starting BP** increases the BP available at the beginning of a run.
- **Building strength** increases base buildings' maximum HP and strengthens their attacks and abilities where applicable.
- **Repair effectiveness** increases HP restored per BP spent, including repairs used to rebuild destroyed buildings.

The store does not sell extra weapon slots, extra gear slots or larger level-up offers. Defender-specific slot bonuses are described under Defender identity in game_design/games/kill_base/design/defenders.md.

Each solo upgrade has a maximum level and a Gem price for each level. Buying more levels in the same category increases that category's price. Purchases affect only their own category's prices. Buying order across categories does not change the total cost of maxing the store.

The first purchase takes roughly three short failed runs to afford. Maxing the store for the first time targets about a month of playing roughly one round each night before sleep, or approximately 30 rounds. This pacing includes early failures and the longer runs that become possible as the player gains upgrades. Kate's reference is playing in bed before going to sleep, with time for about one round. Exact prices, effects and level caps depend on playtesting.

**Purchasing.** Selecting an upgrade shows its current effect, what the next level adds and the next level's Gem price. Buying applies that level immediately without a separate confirmation.

**Full-refund reset.** A full reset removes all purchased upgrades and refunds every Gem spent on the current purchases. Unspent Gems stay in the balance. Players can immediately reallocate the entire balance without a fee. A confirmation shows the refund and explains that the purchased upgrades will be removed.

### Generation

Players can max out every solo upgrade at once. Once they do, they can choose to advance a Generation for prestige by paying an additional Gem cost. This cost is modest compared with the total cost of maxing the store. Advancing deducts that cost from unspent Gems, clears all purchased upgrade levels and keeps the remaining balance. It does not refund the purchases cleared by advancing. Players can spend retained Gems and earn more to rebuild their upgrades. Advancing a Generation is separate from the full-refund reset.

Before advancing, a confirmation shows the Gem cost and remaining balance and explains that all purchased upgrades will be cleared without a refund. Advancing requires enough unspent Gems to pay the cost.

Generation starts at 0 on a fresh save and stays hidden until the player earns Generation 1 through their first advancement. Generation 0 is never displayed. Once earned, the Generation number appears beside the player's multiplayer lobby name and on the store's upgrade screen. Generation grants prestige only, with no gameplay benefits in either mode. Players sharing one device use its one save and share its Generation, with no separate treatment for guests.

### Scoring

**Disconnected players.** When the group reaches results, show the score each departed player earned before disconnecting. Returning as a spectator does not create a second score.

Each player’s score includes kills, total damage dealt, repairs, teammates revived, survival time, damage contributed against bosses, pickups collected and BP spent on building upgrades. The completion bonus counts once, at the clear. Spending on upgrades counts separately from repairs. The difficulty multiplier applies to the running score before conversion to Gems. Only newly earned Gems enter the balance. Higher effective player counts, including Override Player Count, give higher multipliers.

## Leveling up

Leveling up immediately grants the Defender’s predefined stat increases and banks one choice. Choices can accumulate. Combat continues throughout the process in solo and multiplayer.

1. The upgrade button shows **Level Up Now** and **Cancel**.
2. **Cancel** closes the prompt and keeps all pending choices for later. Nothing has been rolled yet.
3. **Level Up Now** rolls one offer for a banked choice. The player picks an upgrade or selects **Discard**. Either action spends one choice. Discarding preserves the level and its stat gains.
4. With more choices banked, **Level Up Now** and **Cancel** appear again before the next roll. With no choices left, the prompt closes.

## What can appear in an offer

Each weapon and piece of gear has its own fixed upgrade sequence across runs. Choosing an upgrade immediately applies the next level, keeping the player to one decision during combat.

Before the player chooses, each weapon or gear offer shows exactly what the offered level grants. The offer lists exact stat changes and changes in behavior, such as adding a backward shot while keeping the forward shots. Players need to know when an upgrade will change how they use a weapon.

Weapons and gear have separate slot limits but share one random pool. An offer can contain only weapons, only gear or a mix.

**Offer size.** A standard roll offers four choices. The count can be any positive integer, with no fixed maximum. Two to six is the expected range in play. Active buffs and debuffs determine the count when the Defender gains a level. Each banked choice retains that count. Later changes cannot increase or reduce it. This prevents banking levels to exploit a future buff or wait out a debuff.

Only the count is fixed at level gain. The options roll when the player selects Level Up Now, using the weapons and gear eligible at that moment.

Eligibility updates after every choice.

- A new weapon or piece of gear needs an open slot in its own track. If weapon slots are full, a weapon offer can only upgrade an owned weapon. The same rule applies to gear.
- Each weapon or piece of gear has its own maximum number of upgrades. Upgrades use no extra slot. Fully upgraded weapons and gear leave the pool.
- With both tracks full, offer only upgrades. If fewer distinct choices remain than the roll calls for, only those choices appear.
- The fallback offers a choice between personal XP and team BP only when every weapon and gear slot, including any extra slots, is filled and all equipped weapons and gear are fully upgraded. The usual discard option still applies.

## Stats and earnables

| Defender stat | Meaning |
| --- | --- |
| HP | Remaining or maximum health, depending on context. The pre-run character sheet shows maximum HP. |
| XP | Experience earned. Players level up by gaining XP. |
| Recovery | Regenerates HP passively over time. It has no effect on healing received from other sources. |
| Armor | Reduces incoming physical damage. |
| Resistance | Reduces incoming magical and elemental damage. |
| Reach | Pickup radius for all ground pickups the Defender can collect, including heals, buffs, magnets and screen-wide effects. |
| Move Speed | How fast the Defender moves. |
| Power | Scales physical damage. |
| Mind | Scales magical and elemental damage. |
| Luck | Influences all chance-based outcomes, including critical hit chance, drop rates and treasure quality. |
| Attack Speed | Affects how often every weapon attacks, including weapons that trigger periodically. |

See Leveling up for what each level grants.

- **XP sharing.** The earner keeps the full solo amount. Each connected teammate receives 20% of the original award divided by N, the number of players at Start minus one. N stays fixed through elimination, disconnects and Keep Fighting. A departing player’s share is not redistributed. Spectators and empty spots do not count. Players awaiting revival and permanently eliminated players still count and receive XP. Difficulty overrides do not change N. With no teammates, there is no split.
- **Sources.** Ordinary pickups, building activities and the XP fallback all share XP. A teammate’s share can trigger a level-up and bank a choice. Shared XP does not generate further shares. Magnets give everyone the full amount instead.
- **Precision.** XP accumulates to two decimal places. Each positive XP award rounds to the nearest hundredth, with a minimum of 0.01 XP. Zero awards remain zero. The display shows completed whole points while the remainder carries forward. In a ten-player group, 1 XP gives each of nine teammates 0.02 XP. Ten players is a sizing example, not a lobby limit.
- **Buildings** have HP and a level. Upgrading a building raises its level. An upgrade can strengthen the current ability or change what the building does.
- **Base Points (BP)** are the team’s currency for buildings during a run. BP dropped by enemies enters the team balance only when collected. Players can also choose BP when every weapon and gear slot is filled and all weapons and gear are fully upgraded. Any player can spend shared BP at any time on available building actions without approval from the host or teammates. Repairs and upgrades draw from the same BP balance.

## Loot and pickups

**Weapons and gear.** Players never drop their weapons or gear, including on death, elimination or disconnect. A disconnect creates no pickups.

**Ground rewards.** Every kill source follows the same XP, BP and loot drop rules, including Defenders, automated defenses, enemy explosions and Annihilation. XP and BP from enemy kills stay where the enemy fell until collected. The Defender who picks up XP gets the full amount and teammates get their usual share, regardless of who landed the kill. Any Defender can collect BP for the team.

**Luck on drops.** For kills directly attributable to a player, use that Defender’s Luck. Annihilation uses the Luck of the player who collected it. Automated defenses, environmental hazards and enemy-on-enemy kills use the team’s average Luck. Each kill resolves separately, including each link in a chain reaction.

**Team Luck.** The average includes every starting Defender for the entire run. Connected players contribute their current Luck, including while awaiting revival or permanently eliminated. A disconnected player keeps contributing their last permanent Luck, including gear. Temporary Luck effects expire on their original schedules. Spectators add no contribution. A player who returns to watch retains only the original contribution. This keeps departures from changing the odds simply by removing a high or low value.

**Items.** Players equip weapons and gear and pick up items.

**Ordinary pickups.** The first eligible Defender to collect a pickup gets it. If several reach it in the same frame, collection order decides. No particular winner is guaranteed. Healing is consumed even at full HP, regardless of who else needs it. Other pickups include temporary buffs and screen-wide effects. A pickup’s effect can reach beyond the collector.

**Temporary buffs.** For each Defender, temporary bonuses to the same stat stack across pickups and building activities in either order. Each adds its strength to the active bonus and its duration to the time remaining. The combined bonus lasts until that timer expires. Copies collected together by a magnet count individually.

**Screen-wide pickups** take effect when collected.

- **Freeze** temporarily prevents all enemies on screen from moving or attacking.
- **Annihilation** damages every enemy on screen according to that enemy’s **Annihilation Damage** stat. Most ordinary enemies take 100% and die. Elites take substantial damage but survive a single use at full health. The percentage is applied to maximum HP, so a wounded elite can die from the hit. Kills leave the usual drops.
- **Time Dilation** temporarily slows all enemies on screen and their projectiles.

**Boss artifacts.** If bosses drop unique artifacts, each player gets a personal drop visible to everyone. Only its owner can collect it through Reach. Any player’s magnet can collect it on the owner’s behalf.

**Ground pickups.** Pickups sit still without idle animation until collected.

**Magnets.** A magnet sweeps up all loose pickups. Collected BP goes to the team. The player who grabbed the magnet takes the ordinary items. Personal artifacts go to their respective owners. Every teammate gets 100% of the XP collected, replacing the usual partial share so nobody loses out on XP they were about to collect.

---

## Open questions

- What are the scoring weights, difficulty multipliers and Gem conversion rate? Do repairs score by HP restored or buildings repaired?
- What are each store category's numerical effects, level caps and prices? Are stat increases fixed additions, percentages or a mixture? Which values does building strength improve for each building's attacks and abilities?
- What is the modest Gem cost of advancing a Generation relative to the total cost of maxing the store?
- How much fallback XP or BP is appropriate given that shared XP can trigger another level?
- How can players read larger offers during combat?
- What cooldown suits the proposed Ice Shield and should damage over time trigger it?

## Ideas under consideration

The proposed base limits are five weapons and five pieces of gear. Treasures could grant extra slots. Defenders could also have different base offer sizes.

**Ice Shield (gear idea).** Freeze enemies in a radius around the Defender so they can push through the crowd without taking contact damage from frozen enemies. Enemies outside the radius remain active. The Defender takes normal damage from the triggering hit before Ice Shield automatically freezes nearby enemies. This applies to both contact and ranged hits.

## Potential playtests

### Behind the front line

One player earns no direct XP. Have one, two and then four teammates each earn 100 XP per second through ordinary play. The player behind the line receives 20 XP per second in each case. Repeat with many small pickups to see whether fractional shares add up. A magnet should still give everyone the full amount.

### A teammate falls

Start with four players. One earns 30 XP. Each other player gets 2 XP. Repeat with one awaiting revival, then permanently eliminated. All three shares stay at 2 XP. Disconnect one teammate. On the next 30 XP award the remaining two teammates still receive 2 XP each. With the earner fully upgraded, try a sample 30 XP fallback while a teammate is 2 XP short of leveling up. The teammate gains a level without generating another round of shares.

### Many small pickups

Try ten players. Compare 100 separate 1 XP pickups with one 100 XP pickup for the same collector. Each teammate earns 2 XP from the small pickups and 2.22 XP from the large one. Ten pickups of 10 XP each yield 2.20 XP per teammate. After 49 small pickups, 0.98 XP displays as 0. The fiftieth brings it to 1. A positive share below half a hundredth still awards 0.01 XP.

### A turret after a disconnect

Try a group with Luck values of 10, 10, 10 and 50. Compare turret kills after the highest-Luck player leaves and after a lower-Luck player leaves instead. Keeping all four contributions holds the average at 20 in both cases. Repeat with a temporary +20 Luck bonus on the departing player. The average stays at 25 until the bonus expires, then returns to 20. Rejoining as a spectator adds no second contribution.

### Same performance, different difficulty

Compare identical base scores for a solo player at four-player difficulty and four friends at default difficulty. The same multiplier should apply. Have the four friends override difficulty down to one. For the same base score, each should now receive the lower solo multiplier before gem conversion.

### Splitting the work

Have one friend deal most of the boss damage while another repairs a turret, revives a teammate and lands the final hit. Verify that the first gets credit for boss damage and the second gets credit for repairs, revival and the kill. Spend BP on both repairs and upgrades. Only the upgrade payment should count toward upgrade spending. Check that both players receive the stage completion bonus.

### Getting demolished still counts

Lose an early solo run after killing a few enemies. Check that the results show how the run stats contributed to the score and how many gems it earned. Compare with a stage victory followed by Extract and a victory followed by defeat in Keep Fighting. Check the balance before the clear and again before choosing. Both wins pay the bonus immediately. Both runs go through awards without a second payment. Repeat with the group abandoning Keep Fighting and verify the win still appears. Spend earned gems on a stat upgrade and verify the change in the next solo run.

### One purchase from a new Generation

Start with a fresh save and check that Generation 0 is hidden in the store and lobby. The first advancement earns Generation 1 and reveals the Generation display. Reopen the game and check that the earned number remains visible.

Max out every upgrade except one. Buy the final level with Gems left over. Verify that the player can keep playing with everything maxed until they choose to advance. With too few Gems for the advancement cost, advancing should remain unavailable. Earn enough, open the confirmation and cancel; purchases, Gems and Generation should stay unchanged. Confirm advancement and check that the cost is deducted once, the remaining balance is retained, all purchases are cleared and a full reset cannot reclaim the advancement cost or Gems spent in the previous Generation. Before buying anything, compare the same Defender's starting stats with a fresh save. They should match. Join a multiplayer lobby and check that friends can see the new Generation beside the player's name without any change to gameplay. Add a second local player and verify both display the shared save's Generation. Return to the main menu, open the store and spend retained Gems. Check that the new Generation appears on the upgrade screen.

### Earning the first purchase

With a fresh save, play short failed solo runs using the proposed prices and Gem conversion. Observe whether the cheapest first upgrade becomes affordable after roughly three attempts. Compare the same map and Defender with few purchases and a maxed store. Observe frequent deaths and unlikely clears with few purchases. Across repeated runs with good play and reasonable rolls, compare the fully upgraded clear rate with the roughly 90% target. Use the results to adjust upgrade effects, prices and Gem earnings.

Follow a fresh save through roughly 30 rounds, using a one-round bedtime session as the reference. Observe whether the player can max the store in about a month as failures give way to longer runs and higher Gem income. Use this progression to tune the total store cost rather than extrapolating only from either early failed runs or fully upgraded victories.

### A fresh solo build

Start with 100 Gems. Try an upgrade capped at two levels costing 10 and 25 Gems. Buy both and check that no third purchase is available. Spend another 40 Gems on a starting life. Reset with 25 Gems left. Both upgrades should return to their unpurchased state and the balance should be 100 Gems. Reset again to check that the balance stays at 100, then spend it on a different build.

### Bringing a first-time player along

Buy a base stat increase and a starting life in the solo store. Start solo runs with two different Defenders, including one run with higher player-count scaling. Both should receive the stat increase and start with the extra life. Then join a first-time player in multiplayer. Pick the same Defender and compare starting stats and available weapons and gear. Both players should have the same options, starting lives and stats, even if the host sets difficulty to one player. Finish the run and check that both players earn gems. Spend those gems on a solo upgrade and rematch with the same Defenders. Their starting stats should still match.

### Stacking temporary buffs

Try a pickup that grants +10% Attack Speed for 10 seconds. With 4 seconds left, collect two more copies by magnet. Check that the bonus rises to +30% for the next 24 seconds, then expires completely.

Try a team-wide building bonus of +20% Attack Speed for 15 seconds while one Defender has 4 seconds left on a +10% pickup. That Defender should get +30% for 19 seconds. A teammate with no existing buff gets +20% for 15 seconds. Repeat with the building first and check that the pickup adds strength and time only for its collector.

### Pocket Wi-Fi

Equip Pocket Wi-Fi and place pickups just beyond the Defender’s original Reach but inside the enlarged radius. Try XP, BP, a heal at full HP, a buff, Freeze and a personal artifact in separate trials. Each should be collected without stepping on it. A friend’s artifact should stay put. Repeat with a magnet and check that it delivers the artifact to its owner.

### A contested pickup

Have two eligible Defenders reach the same heal in one frame. Either can collect it. Only one consumes it.

### First to the heal

A Defender at full HP steps on a heal while a friend is hurt. The pickup disappears. The injured friend receives no healing and cannot collect it later.

### Someone else’s artifact

Two friends can see both personal artifacts after a boss falls. Walk over the other player’s artifact and verify it stays put. Then grab a magnet with both artifacts, a heal and a personal buff still on the ground. Each player should receive their own artifact. The magnet user takes the heal and buff.

### Annihilation followed by a magnet

Trigger Annihilation with ordinary enemies set to 100% Annihilation Damage and a full-health elite set to 40% outside pickup range. The ordinary enemies should die and the elite should retain 60% of its HP. Repeat with an elite at 350 of 1,000 HP. The same 40% hit deals 400 damage and kills it. Check that XP and BP remain where enemies fell and ordinary loot can drop. Collect a magnet and verify that everyone receives the full XP and any loose BP is credited to the team once.

### A friend grabs the magnet

One Defender is about to collect 30 XP. Another grabs a magnet that collects those 30 XP plus 70 elsewhere. A third is repairing the base. All three should gain 100 XP each, with no extra partial share. Check that the next ordinary XP award still uses the usual sharing rate.

### Leveling up in a crowd

A Defender gains three levels while surrounded. All three stat increases should already apply. Open the prompt and cancel. All three choices remain banked and no options have been rolled.

Once clear, choose Level Up Now and take a weapon. At the next prompt, choose Level Up Now again and discard an offer that clashes with the build. Enemies close in. Cancel at the third prompt. The Defender keeps the weapon, all three levels of stat growth and one unspent choice. Reopen later and take the last upgrade. The prompt should close. Repeat solo and in multiplayer with combat continuing throughout.

### Changing the number of choices

With plenty of eligible weapons and gear, compare a standard four-choice roll with rolls set to one, two, six and seven choices. Seven checks that six is a guideline. Even with one choice, the player can still discard. With six choices, can the player read the offer while dodging?

### Banking across buffs and debuffs

With plenty of eligible weapons and gear, bank one level during a two-choice debuff. Let it expire, bank a normal four-choice level, then activate a six-choice buff. Spend the debuffed level while buffed. It should still offer two choices. Cancel before the next roll, earn another level during the buff and wait for it to expire. The normal level should still offer four choices and the buffed level six. Each roll should reflect weapons and gear picked on previous rolls.

### Upgrading gear

Read the stat change shown for a piece of gear before choosing its upgrade. Check that the applied change matches the displayed amount. Its next effect should apply immediately without a second prompt to choose an effect. Upgrade the same piece of gear from the same level in another run and check that it grants the same effect.

### Spending the last few upgrades

Fill the weapon slots and leave one gear slot open. Check that the roll can offer new gear and upgrades to either track, but no new weapons or fully upgraded choices. Take the last piece of gear. Both tracks are now full, so only upgrades can appear.

With only two eligible upgrades, a standard four-choice roll should show exactly those two, without XP or BP. Take one. With one upgrade left across the entire build, discard it. It should remain eligible next roll. Take it this time. The next banked choice should offer XP or BP. Try XP just below the next level and check whether the reward plus teammate shares can sustain repeated rolls without further play. Repeat solo with the store's XP gain upgrade maxed, since it also increases fallback XP.

Give the fully upgraded Defender an extra weapon slot. The next roll should offer new weapons. XP and BP should return only after the new slot is filled and its weapon is fully upgraded.

### A familiar name returns

Start with 100 Gems on Sam’s device. Use sample amounts of 12 Gems earned during play and a 5 Gem completion bonus. Check for 112 before the clear. Disconnect, rejoin as a spectator and watch the team win. Verify that results show Sam’s pre-disconnect score exactly once. Repeat without rejoining and check the same score appears. In both cases expect 112 after results and restart. Repeat with Sam eliminated but connected at victory. Expect 117 before the team chooses Keep Fighting. Disconnect immediately after that choice and verify 117 on restart.

### A friend on the couch

Use a save with an extra solo starting life. Add a second player on the same computer without choosing a guest profile. Join a multiplayer game and pick the same Defender twice. Both local players should have the same starting lives as a remote friend using that Defender. Level one local Defender and verify the other still has independent upgrade choices.

Repeat with only two people sharing one computer. Neither gets the extra solo life. Start with 100 Gems. Use sample scores worth 12 and 7 Gems respectively. Verify that the shared balance reaches 119 Gems and stays there after reopening results. In a mixed group, a remote friend’s award goes only to their own device.
