# Kill Base | Defender selection, Start and rematches

**Defender availability.** The host chooses the setting, map, enemy pool and modifiers within the scenario’s rules. **Allow Duplicate Defenders** defaults to on. With it off, each participant must pick a different eligible Defender, so capacity cannot exceed the eligible roster. Raising capacity past that count automatically checks **Allow Duplicate Defenders**. With no eligible Defenders, repeats cannot make a run playable.

**Turning off duplicates.** If capacity exceeds the eligible roster, the host sees the proposed capacity and the names of everyone who would move to Watching before confirming. Confirming reduces capacity to the eligible roster size and disables duplicates together. Cancelling leaves settings, participants and picks unchanged. With no eligible Defender, the minimum remains one and the lobby explains why it needs a playable roster.

**Resolving duplicate picks.** Only participants remaining after a capacity reduction count. For each contested Defender, the first person to select that Defender keeps the pick. Later pickers, including the host, keep their spots but lose the conflicting pick and become unready. Other picks remain intact.

**Multiplayer readiness.** Participants choose an eligible Defender and press **Ready** separately. **Unready** immediately releases the Defender and keeps the playing spot. **Back** from Defender selection returns to the multiplayer lobby with the same effect. Back clears Ready and releases even an unconfirmed pick.

**Between rounds.** The lobby retains its host, settings, playing spots and Defender picks while results are visible. Ready clears at round end. Players reviewing results remain marked as playing if they held a playing spot. Pressing Unready manually still releases the pick.

**Host Start.** With at least one participant, the host can start below capacity even if some participants have no pick. All valid picks stand regardless of Ready status. Participants without picks, including a playing host, receive eligible Defenders. With duplicates off, assignments use distinct remaining Defenders. If no legal lineup exists, the lobby stays open and explains why. Empty slots and spectators require no picks. The last Ready never starts the run automatically. Default difficulty follows the number playing at Start, excluding spectators and empty slots.

**Starting during results.** If anyone is still reviewing results, the host sees a confirmation prompt before starting. Cancelling leaves the lobby and results unchanged. Confirming closes results and starts the round with the current lineup, including anyone still marked as playing. Spectators keep watching. This lets the group continue when a friend has stepped away.

---

## Potential playtests

### Starting while a friend is away

Sam played Nao and is still on Statistics. Jo is a spectator. Have the host start early, cancel the prompt and check that Sam can still read the results. Try again and confirm. Sam enters as Nao without pressing Ready. Jo stays a spectator. Repeat after results expire and check that the results warning no longer appears.

### Two friends want the same Defender

Start with default settings and have two players pick the same Defender. Both players can press Ready with that pick. Repeat with Allow Duplicate Defenders off. The second player must choose a different Defender.

### Waiting for the last pick

Two friends join the host. The host chooses a curated scenario and finishes setup. Check that character select shows the eligible roster. The host and one friend pick Defenders while the other browses. The first two press Ready. The last friend picks. Have that friend press Ready. Wait a moment to verify the group stays on character select until the host starts the run.

### Three Naos, one remaining claim

Kate hosts. Sam joins play, then Pat. Pat picks Nao first, Sam second and Kate last. All three press Ready. With only Nao and Rin available, Kate confirms turning off duplicates. Pat moves to Watching as the last guest to join play. Sam keeps Nao as the earliest remaining picker. Kate keeps her spot but loses her pick and becomes unready. Kate presses Start without picking again. Verify Kate gets Rin and Sam keeps Nao.

### Three spots for two Idols

With two eligible Idols and repeats off, raise capacity from two to three. Verify everyone sees Allow Duplicate Defenders turn on. A third participant can pick an already selected Idol. Try turning repeats off again. Check that the lobby never promises three distinct picks from two Idols. Check that the confirmation lists the new capacity of two and names the last guest to join play. Cancel and verify all three picks remain. Repeat and confirm. The named guest moves to Watching, capacity becomes two and repeats turn off. The host keeps their spot.

### Four players, four Defenders

Disable duplicates. All four players pick different Defenders and press Ready. Before launch, two want to swap. Use Unready to release both picks immediately. Both unready, keep their playing spots and select each other’s Defenders. The other two stay ready throughout. Both press Ready again. Verify the run waits for the host. Only the host can launch.

### Same Defenders, fresh Ready status

Sam and Pat ready up with Nao and Rin. Finish a round and leave multiplayer results. Verify the same host and settings remain, Sam still has Nao, Pat still has Rin and neither is Ready. Have the host press Start immediately. Verify both keep their picks. Repeat with Sam pressing Ready and then Unready before Start. Only Sam’s pick clears.

### Back to a full lobby

With all spots taken and duplicates off, Sam picks Nao and presses Back. Verify Sam returns to the lobby with no pick, still playing. A spectator cannot take the spot. Another participant can pick Nao immediately. Repeat after Sam presses Ready and check that Back also clears Ready.

### A ready player disconnects before Start

Fill four spots with duplicates off. Sam picks Nao, presses Ready and disconnects. Verify a spot opens immediately. Jo, who was watching, asks to play and picks Nao without waiting for Sam to return. Repeat with Sam disconnecting before pressing Ready.

### Start during a swap

With four players, four eligible Defenders and duplicates off, have two players press Unready. Start before either picks again. Verify both join combat with different remaining Defenders. The other two keep their picks. Repeat with duplicates enabled, more players than Defenders and a spectator. Everyone playing gets an eligible Defender and the spectator keeps watching.

### Selected but not ready

With only Nao and Rin available and duplicates off, Sam selects Nao without pressing Ready. Kate hosts and presses Start without selecting anyone. Verify Sam enters as Nao and Kate gets Rin, even if Kate appears first in the lineup.
