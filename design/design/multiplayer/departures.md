# Kill Base | Disconnects and abandon votes

For automatic host succession, see game_design/games/kill_base/design/multiplayer/hosting.md.

## Abandoning a multiplayer round

**Vote Abandon** asks the group to end the current round. More than half of all eligible voters must vote yes to end the round. Abstentions leave the threshold unchanged. A tie fails and play continues. Each eligible player has one vote, including the host if eligible.

**Who votes.** Anyone who started as a player and stayed in the session can initiate an abandon vote and cast a ballot. This includes living players, players awaiting revival and permanently eliminated players. Leaving ends it for the rest of the round. Anyone who rejoins returns as a spectator without a vote or control of their former Defender. A host sitting out has no ballot and retains the separate host action below.

**Connection loss.** A disconnect counts as leaving immediately. The departing Defender immediately disappears from the arena and cannot be revived. Nothing drops. Difficulty stays the same. There is no grace period because the group cannot reliably identify a returning player. Even someone returning seconds later under the same name joins as a spectator. If a living Defender remains, the remaining players decide whether to continue or abandon using the usual controls.

**Abandon Round** is a separate host-only action. The host can end the round directly without starting or winning a vote.

**Leaving during a vote.** When a voter leaves, their ballot stops counting and the required majority immediately adjusts to the remaining eligible voters.

**Voting window.** Voting lasts up to 30 seconds. The round ends as soon as a majority votes yes, including when a departure creates a majority. If time expires without a majority, the vote fails and play continues.

**“No fanfare for quitters.”** Whether the vote passes or the host ends the round directly, abandoning before victory returns everyone straight to the lobby. There are no results or awards. Players keep earned Gems and receive no completion bonus. Abandoning during Keep Fighting preserves the win and bonus and proceeds to awards.

---

## Ideas under consideration

The host’s **Abandon Round** could ask “End this round for everyone?” Separate messages could distinguish a host decision from a successful vote. A failed vote would leave the host action untouched.

## Potential playtests

### Vote Abandon or host decision

With four eligible voters, split the vote 2–2 with the host voting yes. Play continues. Repeat with three yes votes and one no. The round ends. In a fresh round, have the host use Abandon Round without a vote. Verify the round ends for everyone. Guests should never see that direct action.

Try both routes before the team wins. With 12 Gems earned on top of 100, verify that everyone returns directly to the lobby without results or awards and the balance remains 112. Repeat during Keep Fighting and check that the win stands and awards appear.

Start with four playing and two watching. Have Sam initiate an abandon vote while awaiting revival. Repeat after permanent elimination. In both cases, Sam and two teammates vote yes and the fourth votes no. The vote passes 3–1. Neither watcher gets a ballot. Repeat with Sam leaving and rejoining before the vote. Sam can neither initiate nor vote. The three remaining starters can do both.

With four eligible voters, two yes, one no and one abstention fails. Three yes votes pass. With five eligible voters, two yes and three abstentions fail. Three yes votes still pass.

Start with four eligible voters. Sam votes no, two friends vote yes and the fourth has yet to vote. Sam disconnects. Two yes votes now meet the majority of three. End the round immediately. Repeat with Sam voting yes alongside one friend, one no and one pending. When Sam leaves, only one yes remains. Two are required. Let the 30 seconds expire without another vote and verify that play continues. Repeat with the last player voting yes at 20 seconds. End the round then.

### One fewer Defender, same difficulty

Start with four players and no override. Disconnect a player carrying upgraded gear. Verify the Defender disappears immediately and nothing drops where they stood. Repeat while they await revival and confirm teammates can no longer revive them. Compare the next wave with the same wave in a four-player run. Enemy count, HP and reward scaling should still use four. Repeat with Override Player Count set to eight and verify eight-player scaling persists.
