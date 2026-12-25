# Kill Base | Lobby participation and capacity

**Room for one more.** The host sets capacity in people, including a playing host. The group can grow to include everyone who shows up. Players on one computer have separate picks and controls. Override Player Count affects difficulty only.

**Lobby names.** Lobby names have no player numbers. Matching names receive letter suffixes such as Sam (A) and Sam (B). Everyone sees the same labels, including in the host transfer menu. Unique names need no suffix.

A Generation number appears beside a player's lobby name only after they earn Generation 1. Generation 0 stays hidden. See Generation in game_design/games/kill_base/design/progression.md for shared saves and prestige.

**Round numbers.** At Start, Defenders receive P1 onward in lineup order. Spectators stay unnumbered. Numbers stay fixed through revival, elimination, host transfer and Keep Fighting. A disconnect leaves a gap. A returning spectator gets no number. Numbers expire on return to the lobby. The next round assigns new ones.

**Lobby and participation.** Entering the lobby lets a friend watch or explicitly join the game. The host sets capacity for active players and can raise or lower it in the lobby. Spectators use no playing slots. Open slots go to the first people who ask to play, regardless of when they entered the lobby. A participant can sit out and free a slot. If a player disconnects before Start, immediately free their playing slot and release their Defender pick, even if they were Ready. Anyone arriving during a run spectates. Once the host starts, all spectators, including the host, must wait for the next round to join play, even with an open spot. Host priority applies when forming the next lineup. Keep Fighting continues the same round.

**Leaving the lobby.** Back offers everyone, including the host, exactly two choices. **Cancel** keeps the lobby and all selections intact. **Leave Lobby** disconnects only the person leaving and releases their spot and pick. If the host leaves, automatically transfer hosting to a remaining member using the lobby ranking in game_design/games/kill_base/design/multiplayer/hosting.md. The host cannot close the lobby for everyone.

**Changing capacity.** Capacity is at least one. When capacity drops below the number playing, guests move to spectating in reverse order of joining play until everyone fits. The host keeps their spot. Displaced guests stay in the lobby and must opt back in when a spot opens.

**Host priority.** The host can voluntarily sit out a round and still run the lobby. Guests can fill every slot. When the host rejoins a full lineup, the last guest to join play moves to spectating. The host can instead raise capacity first and take the new spot without displacing anyone.

---

## Potential playtests

### Room for one more

Set capacity to five. Join from separate computers with duplicates on. With four playing and a spectator watching, verify Start is available after all four press Ready. Start and check four-player scaling. Repeat setup. Bring in the fifth and have everyone pick Nao. Verify five distinct players can identify, move and aim their own Defenders after the host starts. Repeat with a larger group chosen that night. Record any practical limit and what failed first.

Try inviting a sixth friend before launch. Raise capacity without recreating the lobby. Check whether existing picks survive. For the shared-screen probe, put two of the six on one computer. The lobby should still show six people, each with a pick. At difficulty one, all six should retain independent controls and multiplayer progression rules.

### Four playing, two watching

With four playing, lower capacity to three. Even if the host joined play last, the most recent guest moves to Watching. Lower capacity to one and verify only the host remains. Verify zero is unavailable. Repeat the four-to-three step. Raise it to four. Nobody returns automatically. Have a different watcher claim the open slot before the displaced player tries. Only the first request succeeds. Have the new participant sit out and the displaced player join again. Start with everyone playing ready. A late friend should see the live game as a spectator. Repeat with spare capacity.

### The host sits out

Set capacity to one. Kate sits out as host and Sam takes the spot. Kate can start the round once Sam picks and presses Ready. Back in the lobby with Sam still playing, Kate rejoins at capacity. Sam moves to Watching and stays in the lobby. Repeat with Kate raising capacity to two before joining. Both play. Try with three guests joining in a different order from their lobby arrivals. When Kate returns to a full lineup, only the last to join play moves out.

### Watching until next round

Kate hosts and sits out. A friend arrives mid-wave with an open slot. Neither can join the fight or displace a player, including during Keep Fighting. Once the next lobby lineup is forming, check host priority again.

### A gap in the lineup

Two friends named Sam join Kate and pick Nao. Verify everyone sees Kate, Sam (A) and Sam (B) without player numbers. Open Transfer Host and check that Kate can distinguish both Sams by the same labels. Start with three players. Disconnect P2 and rejoin as a spectator. P1 and P3 keep their numbers and nobody takes P2. Return to the lobby, change the lineup and start again. P2 is available again.

### A guest presses Back in the lobby

Sam presses Back in a full lobby. Cancel and verify Sam stays connected with the same spot, pick and Ready state. Press Back again and confirm. Verify the spot and pick become available. Repeat as a spectator and check that no playing spot changes hands.
