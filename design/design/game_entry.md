# Kill Base | Game entry

## Single Player

Single Player works offline. The player chooses a setting, a map and a Defender, in that order. When Urban Japan and Giant Crosswalk are the only choices, the game opens Defender selection directly. **Configure Run** is optional. Only **Start** launches the run.

**Back** retraces the screens the player visited. From Defender selection it returns directly to the main menu if no setting or map screen appeared.

The main menu also opens the solo store. See Store upgrades and prices and Generation in game_design/games/kill_base/design/progression.md.

During a solo run, the player can pause manually. Runs have no mid-run save or resume after closing the game. See Solo pause and run lifetime in game_design/games/kill_base/design/waves.md.

## Multiplayer

Friends can play on separate computers or share a screen. Each participant chooses and controls a Defender. A server supports several simultaneous sessions. Each session has a host who organizes the lobby and run. The session can continue when that host leaves.

The player enters or confirms a server address and port, then selects **Connect**. No account is required. See game_design/games/kill_base/design/multiplayer/connections.md for version checks and failed joins.

### Creating a game

The host chooses Public or Private, configures the lobby and shares the room code for a private game. The host can remove guests in the lobby. Only the host starts the round.

### Joining a game

A friend selects a public game in the browser or enters a private code. In the lobby they can review the settings, watch or join play. Choosing a Defender and pressing **Ready** are separate actions. The host can start with unconfirmed picks. See game_design/games/kill_base/design/multiplayer/selection.md.

Anyone who joins during play watches until the next round. A host who sits out sees the same **Watching until next round** message.

## Back and replay

| Starting point | Result |
| --- | --- |
| Multiplayer Defender selection | Back releases the pick and clears Ready. The player keeps their playing spot. |
| Lobby | Back offers Leave Lobby or Cancel. Leaving as host passes control to another member. |
| Solo results | Results stay open until dismissed. Defender selection retains the previous pick and settings. The player can change either or press Start immediately. |
| Multiplayer results | **Back to Lobby** closes only that player’s results. The lobby remains active throughout the one-minute review window. |

Players can review their stats and awards before leaving results. See game_design/games/kill_base/design/awards.md. Abandoning before a win skips results. See game_design/games/kill_base/design/multiplayer/departures.md for departures and voting.

---

## Open questions

- When does a new server address replace the remembered one? Should only a successful connection change it?
- What happens to picks and Ready status when a change of scenario shrinks the roster?
- Can the host prepare a capacity change for the next lobby while a round is in progress?
- Should local network play work without a server?

## Ideas under consideration

### Lobby walkthrough

Separate counters such as **Playing 4/5** and **Watching 2** could sit above the lineup. Each participant could show **Choosing**, **Nao · Not ready** or **Nao · Ready**. The host could see who still needs to choose or ready up.

Possible actions include **Join Game**, **Sit Out** and **Full**. If the host returns to a full lobby, the choices could read **Join and move Sam to Watching** and **Increase to 5 and join**. The second action would reserve the new spot for the host. A preview could show any change to duplicate selection or suggest another roster.

### Other entry options

Direct invitations, more retry options, symbols beside matching names and compatible versions with cosmetic differences are possibilities. A custom setup screen could expose curated scenarios, Free Mix and enemy pools. Multiplayer pause, restart and live moderation controls are also possibilities.

## Potential playtests

### Offline evening

Start offline with only Giant Crosswalk available. Back out from Defender selection, return and play as Rin. After the run, return to the main menu, open the store and spend Gems. Quit and reopen offline. Does the next run reflect the purchase? Repeat with several settings and maps. Can the player backtrack without losing their place?

### Two friends, one name

Join the same lobby from two computers with identical names. Try again with two players sharing one screen. Leave the host without a pick while the guest readies up. Can each player identify their controls and tell who can start? Choose two different Defenders and compare personal upgrades with shared BP spending.

### A full lobby

With four playing at capacity five, reduce the limit to three. Sam joined play last among the guests. Can the host and Sam tell who will move to Watching before the change? Raise capacity, then have two spectators try for the open spot. Compare the proposed host actions when the host wants to play.

With two eligible Defenders, increase capacity to three, then turn duplicates off. Does the preview explain both the capacity change and who loses a spot?

### Recognizing friends in the arena

Try the same Defender twice on a shared screen, then split up behind a building. Can both friends identify an incoming attack? Repeat with different Defenders. See game_design/games/kill_base/design/animation.md for the crowded crossing.

### Leaving and returning

Disconnect a guest and then the host, first in the lobby and then during a round. Rejoin immediately with the same name. Compare control, voting rights and retained picks with a voluntary departure. Repeat after a failed code entry or a version mismatch.

### Another solo run

Choose Rin and a nondefault difficulty. Lose, leave results and check that Defender selection shows Rin and the same difficulty. Wait to verify the game stays there. Switch to Nao and press Start. After a win and Extract, check that Nao and the difficulty are selected. Press Start without editing either choice.
