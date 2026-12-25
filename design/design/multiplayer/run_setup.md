# Kill Base | Run settings and modifiers

## What Start fixes

At Start the run keeps its chosen setting, map, eligible content, difficulty and modifiers through Keep Fighting. The host cannot change them mid-run. A new host inherits the same setup. The lineup closes at Start. Eliminations and disconnects do not create openings for new players.

The rules can respond to events without changing the setup. A vote counts the players still eligible to vote. Host succession depends on who remains connected. Losing the Core ends revival. See game_design/games/kill_base/design/multiplayer/departures.md and game_design/games/kill_base/design/combat.md.

## Configure Run

**Controls.** Both modes show **Override Player Count** on the main setup screen. It changes difficulty only. In multiplayer, the host also sets **Number of Defenders** (how many people can play) and **Allow Duplicate Defenders** here. Both modes include **Enemy Fire Spread to Defenders** under **Advanced Options**.

The solo player or multiplayer host can toggle **Enemy Fire Spread to Defenders**. This option controls whether burning enemies can pass fire to Defenders on contact. Ordinary contact damage still applies either way.

For how duplicate picks affect capacity, see game_design/games/kill_base/design/multiplayer/selection.md.

---

## Open questions

- Can hosts combine modifiers freely? Which combinations obscure the action?

## Ideas under consideration

### Game-night modifiers

These options could change a familiar map for one game night.

| Modifier | Effect |
| --- | --- |
| Oops! All Elites | Replace ordinary enemies with elite variants. |
| Glass Cannons | Double Defender damage and halve Defender HP. |
| Random Bullshit Go | Automatically pick a random upgrade at each level. |
| One Life to Live | Disable extra lives and revivals. |
| Fire Sale | Halve BP costs for building upgrades. |
| Infinite Arsenal | Remove the weapon slot limit. |
| Loot Goblin Paradise | Double drop rates. |
| Friendly Fire | Allow Defenders to damage each other. |
| Turbo | Make everything move and attack faster. |
| Surprise Me | Randomly select several modifiers. |

## Potential playtests

### A new host mid-run

Start at four-player difficulty with two Defenders, a spectator and fire spread enabled. Disconnect the host while another Defender is alive. Check that the successor inherits the same difficulty and fire spread setting. The spectator still cannot join play. In the proposed slots variant, check that the chosen mode also persists through Keep Fighting.


### One more round with modifiers

Play a familiar map with its usual rules, then try individual modifiers from Game-night modifiers to try. If combinations are available, try Oops! All Elites with Infinite Arsenal and Loot Goblin Paradise. Which rules do friends ask to play again? Note any combinations that make the action hard to follow.

### Four spots at two-player difficulty

Set Number of Defenders to four and Override Player Count to two. Fill all four spots. Verify the lobby shows 4/4 and everyone can pick. Enable Enemy Fire Spread to Defenders in Advanced Options and return. Both counts should be unchanged. Start and check that all four players participate in two-player waves.

Open Configure Run in solo. Check that the difficulty override is available, the capacity and duplicate controls are absent and fire spread is under Advanced Options.
