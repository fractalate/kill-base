# Kill Base

How many waves can we hold off together, and how long can we last once the base falls? Everyone fights in the field and shares responsibility for keeping the base operational. Losing the central structure leaves the team fighting on without repairs or upgrades to the base.

## Core idea

- Co-op hack-and-slash with a fixed, axis-aligned three-quarter overhead view, loot, twin-stick movement and aiming, and Survivors-style hordes.
- Defenders attack automatically in preset patterns or along the player’s aim. Each level grants Defender-specific stat increases and a choice of weapon or gear upgrade.
- Everyone fights alongside automated defenses on a shared battlefield. Each map defines its starting buildings, their locations and a wave sequence tailored to the setting and Defender roster. Players can specialize buildings along different upgrade paths and run over to damaged structures and repair them during a wave while the Core stands.
- Waves arrive on the map’s clock. Surviving enemies carry over. Win by surviving the final wave and killing every enemy still in play. Keep Fighting activity starts after roughly a couple of seconds while players choose whether to Extract or stay. A run ends in defeat when nobody is alive and revival is impossible; a simultaneous final kill and team wipe is a loss. Keep Fighting brings escalating waves specific to each map without a time limit. Preselected Endless runs also have no cap.

## Theme and releases

In Urban Japan, one talent agency contracts its idols to sing by night and fight aliens and lizard monsters by day. The setting’s weapon and gear pitches draw on Japanese martial arts and everyday city life.

Every release gives everyone the complete game. Packs organize content within it. Friends can replay a curated scenario with its original selection or mix packs freely for a game night. Maps, settings and enemy types can each bring distinct mechanics.

## Design notes

- game_design/games/kill_base/settings/urban_japan/README.md — setting premise, content selection, maps and awards
- game_design/games/kill_base/rosters/idols/README.md — Idols and individual Defender notes
- game_design/games/kill_base/weapons/japanese/README.md — starter and additional weapon pitches
- game_design/games/kill_base/gear/urban_japan.md — equippable gear
- game_design/games/kill_base/settings/urban_japan/buildings/README.md — Core and defenses
- game_design/games/kill_base/design/README.md — gameplay systems and related scenarios by topic
- game_design/games/kill_base/terms.md — working vocabulary

**Content notes.** Keep one file per weapon under its weapon pack. Group gear by setting under gear/. Each roster and enemy pack has a README.md explaining its premise and one file per Defender, enemy or boss. Keep buildings and maps with their setting. Describe visible features and motion alongside the design when useful to artists and implementers. Art files live in the implementation.

## Pick up here

The active milestone is one playable Giant Crosswalk stage from entry and Defender selection through combat, progression, a win or loss, results and replay. Additional map design comes after that stage works end to end. Focus remaining planning on Crosswalk's selected equipment and enemy content, upgrade steps, wave schedule and any choices needed to exercise the full run.

The solo store covers Defender stats, starting lives, XP gain, starting BP, building strength and repair effectiveness. Building strength improves building HP, attacks and abilities. Repair effectiveness restores more HP per BP, including during rebuilding. XP gain increases every XP source, including magnets, building activities and fallback XP. Equipment slots and larger level-up offers stay out of the store. Defender selection can grant extra weapon or gear slots in either mode; specific bonuses remain unassigned. See Defender identity in game_design/games/kill_base/design/defenders.md.

Prices rise only within the purchased category. The first purchase targets roughly three short failed runs; maxing the store for the first time targets about a month at roughly one bedtime round per night, approximately 30 rounds including early failures. A maxed store targets roughly 90% stage wins with good play and reasonable rolls. Full-refund resets and Generation advancement require confirmation. Advancing costs additional Gems, clears purchases without refunding them and retains the remaining balance. Generation is prestige only, shared by local players and hidden until Generation 1. Exact upgrade amounts, caps, prices and the advancement fee need playtesting. See Store upgrades and prices, Generation and Open questions in game_design/games/kill_base/design/progression.md.

Solo has manual pause and no mid-run saving. Closing the game ends the run while earned Gems and permanent progression remain. For possible future Steam Deck play, device suspend is sufficient for Kate's bedtime use case. See Solo pause and run lifetime in game_design/games/kill_base/design/waves.md.

A boss is another enemy within a map's wave; a map can have none. Stage victory requires surviving the final wave and killing all enemies still in play, including carryover. Nobody alive and no possible revival ends the run; a simultaneous final kill and team wipe is a loss.

Keep Fighting activity begins roughly a couple of seconds after the win, while players choose Extract or Keep Fighting during combat. Multiplayer uses a simple majority of eligible participants, using the existing abandon-vote eligibility and departure rules. Fallen participants retain their votes; spectators have none. A majority settles the choice; no majority within 30 seconds means Extract. Solo also defaults to Extract after 30 seconds without a choice; manual pause stops that countdown. Keep Fighting is indefinite in both modes. Its escalation provisionally targets survival becoming effectively impossible around 20 minutes into continuation, including for very strong builds. The 30-second timer applies to the continuation decision. See Winning and being overrun and Ideas under consideration in game_design/games/kill_base/design/waves.md.

XP sharing and team Luck retain the starting lineup. Disconnected Defenders keep contributing permanent Luck while temporary bonuses expire normally. Spectator slots can wait. Their design is in game_design/games/kill_base/design/multiplayer/spectators.md.

The crowded crossing in game_design/games/kill_base/design/animation.md is waiting for playtesting before a decision on teammate weapon opacity. Enemy brainstorming can wait. Server architecture and deployment decisions belong in the implementation project; hosting constraints are in game_design/games/kill_base/design/multiplayer/connections.md.
