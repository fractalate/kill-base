# Kill Base | Waves and round outcomes

## Wave structure

Each map has its own authored wave sequence. The setting and roster shape the rhythm and challenge of the waves. The map schedules waves by elapsed time. Stage mode has a final wave. On a map whose final wave starts at 30:00, that time starts the wave; it does not award a win. A boss is an enemy within a wave, and a map can have any number of bosses, including none.

Waves start on schedule even if earlier enemies are still alive. Those enemies stay in play until killed. There is no separate building phase. Clearing a wave early can create a lull before the next scheduled arrival. Some stretches offer no respite at all.

### Player count and difficulty

Each scheduled wave uses the difficulty count fixed at Start to determine enemy counts. This lets a particular encounter keep its character across group sizes.

Larger parties generally face more enemies. The usual target for two players is fewer than twice as many enemies as one player faces. A modest increase in enemy HP helps make up the difference without turning ordinary enemies into long fights.

XP and BP rewards rise with difficulty. Building upgrades may also cost more BP.

**Override Player Count.** At Start the difficulty count comes from the party size or the host’s override. It stays fixed through disconnects. The host can raise or lower the count for fun, down to one player. Two friends could face eight-player waves, or eight friends could play at solo difficulty. Enemy counts, HP and rewards follow the chosen count. The override leaves the actual party size and solo or multiplayer rules unchanged.

## An ordinary wave

As enemies arrive, automated defenses engage them and players move around the base to fight alongside those defenses. With the Core intact, a player can leave a fight, reach a damaged structure and repair it during the wave.

**Visibility goal.** Friends can follow each other and the action across the whole play area, including the base and every Defender.

## Solo pause and run lifetime

Solo play has a manual pause. Pausing stops combat, the map clock, gameplay timers and building work until the player resumes. Level-up choices and building work continue to use their usual live-combat rules while the run is unpaused.

There is no mid-run saving. Closing the game ends the current run; reopening cannot restore it. Earned Gems, store purchases and Generation persist under the rules in game_design/games/kill_base/design/progression.md.

## Winning and being overrun

**Defeat.** A run ends when no Defender is alive and revival is impossible. A fallen Defender waiting for a teammate to find a spare life cannot keep the run going if nobody can perform the rescue. See Death and revival in game_design/games/kill_base/design/combat.md.

**Last living Defender disconnects.** This counts as a team wipe and ends the round immediately, even if someone is waiting for revival. If the departing player was host, the round’s ranking determines the successor before the lineup clears. The successor hosts the returning group. A wipe during Keep Fighting preserves the stage win.

Players choose **Stage** or **Endless** before the run. Both are available solo and in multiplayer.

| Run type | Solo | Multiplayer |
| --- | --- | --- |
| Stage | Extract or Keep Fighting without a time limit. | Extract or Keep Fighting without a time limit. |
| Endless | No time limit. | No time limit. |

**Stage victory.** The team wins by surviving the final wave and killing every enemy still in play, including enemies carried over from earlier waves. At least one Defender must survive. Bosses follow the same clear rules as every other enemy. Killing a boss does not finish a wave while other enemies remain.

**Simultaneous clear and team wipe.** If the last enemy dies as the team loses its last living Defender with no possibility of revival, the outcome is a loss. No stage win or completion bonus is awarded.

After victory, Keep Fighting activity starts automatically after a brief breathing space of roughly a couple of seconds. Players choose **Extract** to finish or **Keep Fighting** to remain in the same run while combat continues. A later defeat or abandonment cannot erase the win. The completion bonus arrives at the clear, before the choice. Go through awards when play ends, including after Keep Fighting. Each map defines its own Keep Fighting wave sequence. Difficulty jumps sharply after the clear and continues climbing as new waves arrive.

**Solo continuation choice.** The player has 30 seconds from victory to choose Extract or Keep Fighting while combat continues. Either choice applies immediately. With no choice by the deadline, the player extracts. Manual solo pause stops this countdown along with the other gameplay timers.

**Multiplayer continuation vote.** Extract or Keep Fighting is decided by a simple majority: more than half of all eligible players must choose an option. Each eligible player gets one vote. Abstaining does not lower the threshold. Only the round's participants vote, including fallen participants; spectators have no ballot, even when hosting. Voter eligibility and handling of departures follow Who votes and Leaving during a vote in game_design/games/kill_base/design/multiplayer/departures.md.

The multiplayer vote opens at victory and lasts up to 30 seconds. Reaching a majority settles the choice. A majority for Extract ends the run; a majority for Keep Fighting lets the ongoing combat continue. If no majority settles the choice before the 30 seconds expire, the group extracts, including on a tie. Fighting proceeds while ballots are pending. If the team is wiped during this window, the run ends with its stage win intact.

**Keep Fighting never resurrects eliminated players.** Only survivors continue. A friend revived before Keep Fighting activity begins counts as a survivor. No one can revive during the challenge, including while the continuation vote is open, even with the Core intact.

**Unbounded continuation.** Keep Fighting has no time limit in solo or multiplayer. Escalating difficulty eventually makes survival impossible even for exceptionally strong builds. Players who outlast the expected survival time keep fighting against the rising difficulty. Endless also relies on enemy escalation to eventually overwhelm exceptional teams. Eliminated friends can continue watching.

**The feeling of victory.** The group goes from “this is death” to “we’ve defeated death!” A threat can feel inevitable for many runs and still be genuinely beatable. The team has a moment to recognize the achievement even if something else eventually overwhelms them.

---

## Open questions

- What form does a seemingly inevitable threat take and what follows its defeat?
- How much extra XP and BP comes from more enemies versus higher-value drops?
- Can friends keep track of each other if the view scrolls?

## Ideas under consideration

A fixed view could keep the whole map visible. Different waves could scale differently for the same starting party size.

For possible future Steam Deck play, Kate considers device suspend sufficient for setting aside a live run before sleep. This use case needs no in-game save-and-resume feature.

**Keep Fighting difficulty target.** Around 20 minutes into continuation, the difficulty should make survival effectively impossible. This is a provisional tuning target for the escalation, with even very strong builds eventually overwhelmed. Surviving past it does not trigger extraction or a timed ending.

## Potential playtests

### One map, three party setups

Play the same timed encounter solo, with two players, and solo using two-player scaling. Compare enemy counts, HP and available XP and BP before sharing. Both two-player difficulty runs should use the same encounter and reward settings. Check that the solo challenge still follows solo rules for Keep Fighting.

Have two friends set Override Player Count to eight. Check that they can start with two Defenders and face eight-player waves with matching rewards. Keep Fighting should have no time limit.

Reverse the setup. Have eight friends set Override Player Count to one. Check that all eight can play with solo enemy counts, HP and rewards while the multiplayer continuation vote still applies.

Compare the time of the first building upgrade across runs. Try higher BP costs and watch whether the team still has meaningful spending choices.

### Two waves at once

Schedule wave 6 for 05:00. Leave three enemies from wave 5 alive. At 05:00, wave 6 should arrive while all three survivors keep fighting. Replay and clear wave 5 at 04:40. The team gets twenty seconds before wave 6 arrives at the same time as before.

### We’ve defeated death!

A familiar threat has ended several game nights. This time the group defeats it. Can everyone tell what they just pulled off? If the team loses later, ask what they remember as the high point. The goal is for friends to celebrate that breakthrough even on a losing run.

### Winning before Keep Fighting

On a Stage map whose final wave starts at 30:00, verify that reaching that time does not award a win. Try a final wave with no boss, then one mixing a boss with other enemies. Leave enemies alive from an earlier wave. Killing every enemy in the final wave should not award victory while those earlier enemies remain. In the mixed wave, kill the boss first and verify the other enemies still have to die. Clear all enemies with a surviving Defender and check that victory and the completion bonus arrive before Extract or Keep Fighting. Choose Keep Fighting on two maps with different follow-up waves. Check that each map delivers its own sequence and that waves keep getting harder. Lose during Keep Fighting and check that the win still counts.

### Nobody left to rescue us

With the Core intact, let a teammate die without a spare life. Keep the run going while a living Defender can still find a life and rescue them. Then kill the last living Defender with no available revival. The run should end even though the Core stands and the earlier teammate was awaiting rescue. Repeat with an available automatic revival and verify that the run can continue through it.

### The last enemy takes us with it

Arrange for the final enemy and last living Defender to die together with no possible revival. Check for a loss, no completion bonus and no Extract or Keep Fighting choice. Repeat with an ordinary enemy and a boss as the last enemy; their labels should not change the outcome. Compare with a clear that leaves one Defender alive, then a later wipe during Keep Fighting: that run should retain its already-earned stage win.

### One friend is already out

Three friends clear a stage while a fourth is permanently eliminated and has banked upgrades. Begin Keep Fighting activity after the brief breathing space with the vote still open. Verify that only the three survivors fight and the fourth can still vote. Continue until defeat and measure the fourth player's total wait from elimination to their next chance to play. Observe whether the difficulty ramp keeps that wait tolerable without a time limit.

### The players choose what comes next

Clear a stage with four connected participants, one permanently eliminated, and two spectators. Have a spectator host the session. All four participants get ballots; neither spectator does. Three matching votes meet the majority. Two matching votes with one opposing and one abstaining do not, and a 2–2 split has no majority. Let the eliminated participant supply the third matching vote. Verify that they still cannot return to the fight if the group chooses Keep Fighting. Disconnect one voter and check that their ballot is removed and the threshold uses only the remaining eligible participants. If they rejoin to watch, they gain no new ballot.

### Voting while the next wave arrives

Clear a multiplayer stage and leave ballots pending. Keep Fighting activity should begin after roughly a couple of seconds. Move, aim and attack while choosing an option. Check a majority for Extract, a majority for Keep Fighting, a tie and abstentions. A majority settles the choice; an unresolved vote extracts at 30 seconds. A settled Keep Fighting majority should keep combat going past 30 seconds. Wipe before the vote resolves and verify the stage win and already-paid completion bonus remain without another payment.

### Beyond the expected survival time

Verify that both solo and multiplayer groups can select Stage or Endless before starting. Compare all four combinations with exceptionally strong builds. Check that neither Keep Fighting nor Endless has a timed ending. For Keep Fighting, use an artificially powerful build to survive past 20 minutes of continuation and verify that escalating waves continue rather than triggering extraction.

### Can anyone actually last that long?

Watch strong teams enter Keep Fighting with builds earned in regular play, solo and in multiplayer. Record how long they last and what finally overwhelms them. Observe whether survival becomes effectively impossible around the proposed 20-minute mark, including for the strongest legitimate builds. If a build can sustain itself indefinitely or survival routinely extends far beyond that point, revisit the difficulty ramp. Keep the artificially powerful build above separate from balance observations.
