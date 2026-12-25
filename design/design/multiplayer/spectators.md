# Kill Base | Spectating

Anyone joining a live round watches until the next round. A host who sits out can watch and retains host controls. Spectators do not take playing spots or cast ballots.

See game_design/games/kill_base/design/multiplayer/lobby.md for joining play between rounds.

---

## Open questions

- Should a player stop reels individually or hold some for a reroll? How should free spins, odds, XP distribution and effects work?

## Ideas under consideration

### Spectator slots

One possible activity gives spectators a way to help or hinder the team. The following rules describe that variant.

The host chooses the slots mode under Configure Run → Advanced Options in the multiplayer lobby. Solo setup never shows this control. Once the round starts, the mode stays fixed through Keep Fighting. The host can change it again between rounds.

Spectators play slots while watching the fight. In Slots Punish they actively try to make trouble for friends. A streamer can set capacity to one and challenge dozens of spectators to see how much chaos one Defender can survive.

**While dead.** When slots are enabled, players can spin while waiting for a teammate to revive them. If revival becomes impossible, they can keep playing slots until the round ends. They remain participants, keep their Vote Abandon eligibility and receive shared XP as usual. Revival immediately returns control to the Defender. A spin already underway finishes in the background and its result applies as usual. The player cannot start another spin while alive.

**Simultaneous hits.** Every hit takes effect as soon as the spin resolves. If dozens land together, all trigger together. No queue or shared cooldown spaces them out. For repeated timed effects, apply the stacking rule in game_design/games/kill_base/design/status.md. Separate swarm hits still summon separate swarms.

**Spins and payouts.** Play is free. Any currency needed to spin is available free of charge. Most spins pay zero and leave the arena unchanged. The combination that lands determines the effect. Beneficial results can give the players XP, add BP to the team balance or grant another bonus. A punishment gives no XP or BP payout, even in Slots Any.

| Setting | Possible effects on the team |
| --- | --- |
| Slots Off | No slot machine. Friends can still watch. |
| Slots Punish | Harmful effects only. |
| Slots Benefit | Helpful effects only. |
| Slots Any (default) | Both helpful and harmful effects are possible. |

**“You kill it, you win prizes.”** Enemies summoned by spectator slots drop their usual XP and BP when killed. Standard collection and sharing rules apply.

**Ideas to try.** Helpful hits could grant a brief shield, repair buildings or double damage. Punishments could bring an elite, a swarm, faster enemies or enemy regeneration.

## Potential playtests

### Watching without slots

Join mid-wave and watch the arena. Confirm there are no slot controls or payouts. Compare the proposed slots variant with a spectator and a fallen player. Check that the fight, vote controls, revival cues and Start remain visible in their respective views.

### Playing with the proposed slots variant

Compare a single spectator with a crowd. Can players tell where each effect comes from? Can spectators tell which combinations cause the most trouble?

### A spectator hits the jackpot

A friend drops mid-wave and immediately returns with the same name. Verify they cannot control their old Defender or vote. The group keeps playing. With Slots Benefit, have that friend land a jackpot while the team is cornered. Try a brief team shield. Can everyone tell who helped and what happened without losing sight of the fight?

Repeat with Slots Off and check that watching still works without reels or effects. Try a short burst of extra enemies in Slots Punish. Create a fresh lobby and verify Slots Any is selected. Leave the setting untouched and try both outcomes. These effects are examples. Compare one spectator with six spinning at once. Can the team still follow the wave, and do spectators still feel their actions matter?

### One slots mode per round

Check that solo Advanced Options has no slots selector. Choose Slots Punish in multiplayer Advanced Options. Verify the host cannot switch to Slots Off during a wave or after choosing Keep Fighting. Once the round ends, switch to Slots Off in the lobby and verify the next round has no reels.

### One streamer against the crowd

The streamer hosts a multiplayer game at capacity one, selects Slots Punish and starts alone. Dozens of viewers spectate and spin for free. Check that the streamer gets multiplayer progression rules and one-player difficulty by default. The audience takes no playing slots and has no abandon votes.

Most individual spins should do nothing. Have two spectators land swarms just as a third hits an enemy speed boost. Verify both swarms appear and the boost starts at the same time. Repeat with dozens of simultaneous hits and check that every hit takes effect without waiting for another to finish. Can the streamer tell what happened and still react? Can both spectators recognize their contributions? Compare the same wave with one spectator and with dozens. Count effects per minute and watch for stretches where the streamer has no chance to recover.

Check that neither punishment awards XP or BP on landing. Repeat in Slots Benefit with separate XP, BP and bonus combinations. Then try Slots Any and verify a punishment still pays zero resources. In both Slots Punish and Slots Any, kill the summoned enemies. Compare their XP and BP drops with ordinary enemies of the same type at the same difficulty. Verify the drops stay on the ground until collected.

### A revive mid-spin

With slots enabled and the Core intact, die without a spare life. Play slots while a teammate collects XP and finds an extra life. Check that shared XP, banked upgrades and the abandon vote still work. Have the teammate revive you during a spin. Verify immediate Defender control, access to banked upgrades and no new spins while alive. Move and aim while the reels finish. Verify that the result takes effect exactly once, even if it punishes the newly revived player.

Repeat with the Core falling before the rescue. Verify that slots remain playable after revival becomes impossible. With Slots Off, neither waiting for a revive nor permanent elimination unlocks the reels.

### Same hits, different stacking rules

Use a test speed boost of +20% for 10 seconds. Have two spectators hit it together. Repeat with the second hit four seconds later. Run both trials under each rule. These values illustrate the engine and leave the actual speed boost’s rule open.

| Rule | Both hit at 0 seconds | Hits at 0 and 4 seconds |
| --- | --- | --- |
| Add strength, independent timers | +40% until second 10 | +20% until second 4, +40% until second 10, +20% until second 14 |
| Extend duration only | +20% until second 20 | +20% until second 20 |
| Add strength and duration | +40% until second 20 | +20% until second 4, +40% until second 20 |

Verify normal speed returns at the final expiry. Repeat with one application from a building granting the same effect to the same target. The source should make no difference.
