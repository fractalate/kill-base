# Kill Base | Servers and joining games

**Communication.** Kill Base has no in-game text or voice chat. Friends can coordinate on Discord or another service. Joining a call is optional.

**Version matching.** Players and spectators must run exactly the same game version as the server. A mismatch prevents joining. Both versions appear with a message identifying which side needs updating. Offline solo remains available.

**Concurrent sessions.** Several groups can play independently on the same server. Each session has its own host, roster, settings, run and shared BP. A host change or round ending in one session leaves the others undisturbed.

**Hosting constraints.** Kate can run the server on her infrastructure and expects to host a few friends at home with port forwarding. Hardware sizing, deployment details and simulation authority remain implementation decisions. The session must continue when its lobby host leaves.

**Connecting to a server.** Multiplayer lets players enter the server IP address and port. The device remembers the most recent pair and prefills both fields next time. Players can edit either field before connecting. Public listings and private codes apply to the selected server.

**Finding a game.** When creating a session, the host chooses Public or Private. Public sessions appear in the server browser and can be joined directly. Private sessions stay out of the browser and require a room code shared by the host. Both routes follow the same participation and spectator rules. A failed join shows the error in the browser or on the code entry screen. The typed code remains editable.

---

## Potential playtests

### Returning to a server

Connect to one server, restart the game and open Multiplayer. Verify both fields are prefilled. Change only the port, connect to a second server and relaunch. Verify the new pair appears together. As a proposed failure case, mistype an address and check that the next launch still offers the last successful connection.

### Finding a public or private game

Create a public game and find it in the browser on another computer. Join without a code. Repeat during a run and verify the newcomer starts as a spectator.

Create a private game. Verify it stays out of the browser before and after Start. A wrong code should leave the friend outside the session. Check that code entry shows the error and preserves the mistyped code. Correct it in place and check that it opens the correct lobby before Start or the spectator view during play.

### Two groups on one server

Start a public run with a spectating host and a private run with a playing host on the same server. Join each from another computer. Confirm that each group sees its own lineup and that spending BP in one arena leaves the other balance unchanged.

Disconnect the public host abruptly while two Defenders are alive. Check that the successor can continue the same wave with the team’s upgrades and BP intact. Watch for lost progress or repeated purchases. The private group should keep playing uninterrupted. End its round and check that the public run continues.

### Multiplayer version mismatch

Try joining a public lobby from the browser with an older client and spectating a live run with a newer client. Both attempts should fail before admission. Verify the public join returns to the browser with the error. Check that the message shows both game versions and identifies the older side. Verify offline solo still works. Match the versions and retry both routes successfully.
