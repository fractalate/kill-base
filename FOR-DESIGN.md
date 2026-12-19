# Kill Base design handoff — multiplayer and entering a game

Two epics are waiting on design decisions. The first will establish multiplayer with a game server that can run on infrastructure Kate owns. The second will let players launch the game, choose a Defender and enter Giant Crosswalk alone or with friends, even while the map is unfinished.

For each open question, distinguish what the first playable version needs from what can wait. The recommendations below are starting points for discussion.

## What the existing design already says

- [Rules — Before the run and Choosing a scenario](design/rules.md). The host chooses the player count, lets friends join and configures the setting, map, enemy pool and modifiers. Curated scenarios can restrict combinations. Free Mix allows crossovers.
- Everyone, including the host, chooses an eligible Defender. **Allow Duplicate Defenders** defaults to on. The host can start only after everyone has picked. The last pick never starts the game automatically.
- [Rules — Between runs](design/rules.md). Solo store bonuses apply to solo play only. Multiplayer uses equal progression rules for everyone, even when difficulty is set to one player. Multiplayer can still award Gems for the solo store.
- [Technical specification — Pick up here, Scope and assumptions, One run](design/specification/README.md). The first cooperative test currently assumes two players on one computer. Update that assumption to reflect the self-hosted server requirement and decide where local co-op fits.

## 1. Multiplayer experience

Distinguish the **server** that runs games from the **host** who organizes one. A **session** is one group’s lobby and run. A **client** is a game installation connecting to the server. This distinction lets us decide what happens when the host leaves while the server remains available.

| Decision | Questions for design |
| --- | --- |
| Supported modes | Is the first co-op milestone two friends on separate computers, two people sharing a screen, or both? Will LAN play or multiple local players on one online client be supported? |
| Solo availability | Can someone launch and finish a solo run offline? What happens to their progress when they reconnect? |
| Party size | What are the minimum and maximum actual players? Is the host’s chosen count a capacity or a requirement to start? Keep this separate from Override Player Count, which scales difficulty. |
| Creating and finding games | Who can create a session? Can several groups play at once? Do friends join by room code, invitation, browser or another route? Are sessions private by default? |
| Identity and progression | Do players need accounts, persistent profiles or just display names? What follows them between devices? How should duplicate display names appear? |
| Host powers | Who can change settings, remove a player, cancel a lobby, pause, restart or end a run? |
| Disconnect and rejoin | Is the player’s slot reserved? For how long? What happens to their Defender, XP and equipment while absent? What should a returning player see? |
| Host departure | Should leadership transfer, should the run continue without a host, or should the session close? Decide separately for the lobby and a live run. |
| Late joining | Can a new player join after launch? If so, how do they enter, and what level and equipment do they receive? |
| Content compatibility | What should players see if a required pack is missing or differs? Can cosmetic changes coexist? Can the group switch to a compatible scenario without recreating the lobby? |

**Suggested first milestone.** Let two friends on separate computers enter a private game on Kate’s server. Keep solo playable offline. Decide explicitly whether shared-screen co-op remains a separate milestone.

## 2. Provisional menus and game entry

The first menu should lead into a playable run with the content already available. The map, progression systems and final artwork can continue evolving independently.

### Proposed paths

- **Single Player** → choose scenario → configure run → choose Defender → Start → arena.
- **Multiplayer / Create Game** → create lobby → invite friends and configure run → everyone chooses a Defender → host selects Start → shared arena.
- **Multiplayer / Join Game** → find or enter a game → review lobby settings → choose Defender → wait for host → shared arena.

Consider Options and Quit at the main menu. Keep development playtests separate from the ordinary player flow.

### Decisions for the first menu

1. **Solo setup.** Should solo use the same setup screens as multiplayer? Can a player accept defaults and go straight to Defender selection?
2. **Scenario choices.** Where do Curated and Free Mix appear? Is one curated Urban Japan / Giant Crosswalk combination enough initially? Which setting, map, enemy pool and modifier controls must work on day one?
3. **Unavailable choices.** Should unfinished content be hidden or shown disabled with an explanation? What happens when there are fewer eligible Defenders than players with duplicates disabled?
4. **Selection and readiness.** Can players change a pick before launch? Does a pick count as ready? If the host changes the scenario or duplicate policy, which picks must be confirmed again?
5. **Leaving and returning.** Where does Back take each participant? After defeat, completion or a failed connection, does the group return to the lobby, selection screen or main menu? Which settings and picks persist?

## 3. A second playable Idol

[Urban Japan — One possible roster, Last Train](design/settings/urban_japan.md) proposes six Idols. The roster and starter concepts are still pitches.

| Idol | Signature color | Proposed starter |
| --- | --- | --- |
| Nao | Red | Naginata |
| Rin | Electric blue | Paired short blades |
| Suzu | Violet | Echo Microphone |
| Miki | Yellow | Shuriken |
| Aya | Green | Bō staff |
| Rei | Pink | Kusarigama |

**Recommendation.** Use Rin as the second selectable Defender. Her electric blue contrasts with Nao’s red. A palette swap of Nao is acceptable for the prototype. Give Rin a distinct identity and configuration so selecting her exercises the roster and player systems.

- Confirm which Idol to use. Can she temporarily share Nao’s moves and weapon, or does the first test require a distinct gameplay trait? Rin’s proposed strengths are movement and attack speed.
- How should players tell two copies of the same Idol apart? Consider persistent player numbers or symbols alongside signature colors. Check readability when both characters overlap or pass behind a building.

## Scenarios to confirm in design

Build on [Two friends want the same Defender, Waiting for the last pick and Bringing a first-time player along](design/scenarios.md).

- Launch solo, select either Idol and enter Giant Crosswalk. Repeat with the other Idol.
- Create a game and join from another computer. Confirm both players see the same configuration. Leave one pick incomplete, then make the final pick. The group stays in character select until the host starts.
- Pick Nao twice with duplicates enabled. Verify each player can identify and control their own Defender. Disable duplicates and verify the second player can choose the other Idol.
- Start with two different Idols. Confirm independent movement, aim and personal progression, a shared BP balance and no solo store advantages.
- Disconnect a guest, then the host, in both the lobby and the arena. Verify the chosen recovery rules and where each player lands afterward.

## Bring back to implementation

Return the first-release scope, agreed menu paths, session rules, second Idol choice and any decisions explicitly deferred. Record player-facing rules in the design notes and observable examples in the scenarios. Update the cooperative playtest assumptions in the specification.

The server technology questionnaire comes next. It will cover the available machine, simulation authority, networking and synchronization, deployment, authentication, storage, diagnostics, content compatibility checks and operating costs. Those choices can stay with implementation. Draft the two epics and their child tickets after the decisions that affect their scope are settled.
