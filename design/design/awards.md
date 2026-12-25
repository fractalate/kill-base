# Kill Base | Results and awards

## Post-game results

Results open on **Awards**. Players can advance to **Statistics** and return to **Awards** from there. Solo results have no timeout. Players return to Defender selection when they close results. Abandoning before a win skips results.

### Multiplayer results

Players remain in the lobby while viewing results. The lobby shows who is still reviewing them. Each player can select **Back to Lobby** independently. The post-game screens close automatically one minute after the round ends. Any ceremony counts toward that minute. Switching between Awards and Statistics uses the same window.

A host can start early after confirmation. See game_design/games/kill_base/design/multiplayer/selection.md for who enters the next round.

### Statistics

The results show everyone’s run statistics side by side, including kills, deaths, self-revivals, rescues received from teammates, teammates revived, damage dealt and taken, buildings repaired, building HP restored, BP spent, healing received, pickups collected and highest single-hit damage.

### Awards

Every player gets exactly one playful award, even if they lead several categories or none. Each performance award shows the statistic and value that earned it. For example, **Necromancy** could read “Revived 15 Defenders.” An award for attack frequency could highlight hits per second. The award determines which measure appears.

| Award | Goes to the player with |
| --- | --- |
| Human Shield | Most damage taken |
| Absolutely Loaded | Most BP spent |
| Occupational Hazard | Most deaths |
| Maintenance Department | Most building HP restored |
| Loot Goblin | Most pickups collected |
| Unreasonably Violent | Highest single-hit damage |
| Emotional Support | Fewest kills |

### Setting awards

Each setting can add titles to the shared award pool for runs in that setting. These can be random jokes or performance awards based on statistics specific to the setting, such as how often someone upgraded a local piece of gear. Either kind counts as the player’s one award. See Award ideas in game_design/games/kill_base/settings/urban_japan/README.md.

### Keeping awards fresh

Each performance title appears at most once per round. Performance carries the most weight. When players tie on the award’s statistic, the higher overall score wins. This is the same score used for the Gem bonus, described under Scoring in game_design/games/kill_base/design/progression.md. If their scores also tie, the game chooses randomly. Among equally fitting awards, variety and less recently seen titles take priority. A strong performance can still earn the same title across rounds.

Nonsense awards are available from round one. Unused nonsense titles fill the remaining spots first. Once those run out, the game draws from the nonsense pool again, allowing duplicates. Examples include **Probably Three Raccoons**, **Employee of the Month at a Different Company** or **Most Likely to Know a Shortcut**. Everyone’s statistics remain visible.

The lobby retains each player’s history while they stay connected. Disconnecting clears that player’s history even if they rejoin under the same name. Closing the lobby clears all remaining histories.

---

## Ideas under consideration

### Awards ceremony

A ceremony before the awards list gives friends a breather between rounds. It showcases the awards of the three highest-scoring players by overall score. Equal scores use the same random tiebreak as tied awards. A short ceremony of roughly 10–15 seconds is one possibility. Skipping takes only that viewer to the awards list. Everyone else can keep watching. The full awards and statistics remain available afterward.

## Potential playtests

### One friend skips

Try the ceremony with four players. Have the highest scorer skip and return to the lobby. The others should still see that player’s award. Check that the lobby identifies who is still viewing results. Leave one player on Statistics and another on Awards until the minute expires. Both return at the same deadline, regardless of who skipped. Repeat with a tie for third place and check that all viewers see the same podium.

### Solo review

Leave Statistics open for longer than a minute. The player can still revisit Awards before closing results and returning to Defender selection.

### A second look

Read the Necromancy example, open Statistics and compare 15 rescues given with the separate self-revival count. Return to Awards. The same recipient, title and value should appear. Choose Back to Lobby and check that the previous Defender is selected and Ready is clear.

### Who gets Maintenance Department?

Have one Defender patch several lightly damaged buildings while another restores more total HP to a single building. Compare their results side by side. The first should lead in buildings repaired and the second should earn Maintenance Department. Check that the award and the underlying HP totals agree.

### Everyone gets one award

In round one, have one friend lead several categories and another lead none. Include more players than performance titles. Leave two players without performance awards and supply two nonsense titles. Each gets a different joke. Repeat with three players needing jokes. Everyone still gets one award, one joke repeats and all performance titles stay unique.

### Tied leaders

Give Sam and Jo the same highest damage taken. Sam has the higher overall score and receives Human Shield. Repeat with equal scores. With all other factors equal, either can earn Human Shield. Only one receives it. Both retain their full damage totals on the results screen.

### Two kinds of revival

Sam spends a spare life to revive automatically. Later Jo revives Sam. Before returning to the lobby, Sam should see one self-revival and one rescue received. Jo should see one teammate revived. Can both tell who helped whom?

### A change of setting

In urban Japan, have one player collect the most pickups overall and another collect the most while equipped with Pocket Wi-Fi. Check that Loot Goblin and Unlimited Data recognize different achievements. Switch to another setting in the same session. Shared awards should remain available while urban Japan’s awards leave the pool.

### Same friends, fifth round

Sam earns Human Shield. Next round Sam leads both damage taken and pickups. With both titles available, favor Loot Goblin for variety. When only Human Shield fits, favor repeating it over a random joke. Human Shield can only appear once in each round.

Transfer hosting without closing the lobby. Check that award histories remain. Disconnect Sam and rejoin under the same name. Only Sam’s history should be gone. Start a new lobby and check that everyone starts fresh.
