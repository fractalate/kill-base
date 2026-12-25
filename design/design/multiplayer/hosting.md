# Kill Base | Host transfer and succession

**Transferring host control.** In the lobby, the host can choose **Transfer Host** to hand control to anyone else in the lobby, including a spectator. A spectator who becomes host keeps watching until they choose to play. Only host privileges change. The lineup, picks and settings stay intact. Manual transfer is unavailable from Start through the end of the round, including Keep Fighting.

**Automatic transfer on disconnect.** The phase when the host leaves determines priority among connected members. The longest continuously connected person in the highest available group takes over. Time watching counts. Rejoining resets that time.

| Priority | Lobby | During a round |
| --- | --- | --- |
| 1 | Anyone signed up to play, including those still choosing | Living Defenders |
| 2 | Spectators | Players awaiting revival |
| 3 | — | Permanently eliminated players |
| 4 | — | Spectators |

Someone waiting for a revive still has a reason to stay at the controls. A permanently eliminated friend may have walked away.

Everyone sees who took over. The successor stays host when the group returns to the lobby. If the round continues, the successor gains Abandon Round. The former host returns as an ordinary spectator if they rejoin mid-round. Hosting alone never grants a playing spot or vote.

---

## Potential playtests

### Passing host control

In the lobby, Kate hands hosting to Sam while both have selected Defenders and pressed Ready. Check that settings and picks stay put and only Sam can start or transfer control. Start the round. Neither player can manually transfer hosting during combat or Keep Fighting.

Fill both spots with Kate and Sam and have both press Ready. Kate transfers hosting to Pat, who is watching. Verify Pat remains a spectator, both picks stay intact and the count stays at 2/2. Pat can start the round without picking a Defender. Kate stays in play and loses host controls.

In a fresh session Kate hosts. Jo joins first and stays a spectator. Sam arrives before Pat but claims a playing spot after Pat. Disconnect Kate in the lobby while Sam is still choosing. Sam should inherit hosting. Repeat with Kate pressing Back. Verify only Leave Lobby and Cancel appear. Cancel keeps Kate as host. Leave Lobby keeps the group together with Sam as host. Repeat with the same arrival order and everyone playing ready. Start, then disconnect Kate. Verify the run continues, everyone sees Sam become host and only Sam has the direct Abandon Round action. Kate rejoins as a spectator without a ballot or host controls. Finish the round and check that Sam can organize the next one.

Repeat with Sam awaiting revival and Pat alive when Kate disconnects. Pat takes over. Sam keeps a vote. Expect the same outcome with Sam permanently eliminated. In another run, revive Sam before Kate disconnects. Sam now ranks alongside Pat and takes over based on the original connection order.

### Last Defender drops

Jo has watched from the start. Sam joined next and is waiting for revival. Kate hosts and is the last living Defender. Disconnect Kate. The round ends in a team wipe. Sam inherits the lobby ahead of Jo and can organize the next round. Repeat with Sam permanently eliminated during Keep Fighting. Verify the stage win survives.

Repeat with Kate as the only participant and two spectators. The longest-connected spectator inherits the lobby and stays a spectator. Also disconnect a host before Start when everyone is watching. Verify the same fallback without creating a round or recording a wipe.

### Awaiting revival takes priority

Pat joined before Sam. Pat died after the Core fell and Sam is permanently eliminated too. When the last living Defender disconnects as host, Pat takes over by seniority. Also check the succession order with a test lineup where Pat is permanently eliminated and Sam awaits revival. Sam should rank higher even though Pat joined first. The shared revival cutoff may keep this mixed lineup from arising in ordinary play.
