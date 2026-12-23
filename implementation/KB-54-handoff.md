# KB-54 participants and Rin / adjacent KB-55 integration

**User-accepted on 2026-12-22:** “wonderful! this looks great. thanks. done”. KB-54 is Done; the delivered
adjacent KB-55 slice is accepted. KB-55/28 retain their remaining open criteria. KB-25/45/46/47, KB-72/42/43/44 and KB-24 retain their accepted status.
The accepted KB-79 solo-entry and KB-80 DEBUG/menu organization slices remain
intact; their broader integration acceptance is still open.

## Content and authoring

Rin ships in `game/packs/rosters/idols/defenders/rin/defender.tres`. Her complete
`data.stats` profile, optional `data.growth`, sprite metadata and shared
`weapon.naginata` reference belong to that pack. Idols roster membership and
Urban Japan's explicit Defender pool include both Nao and Rin. The existing
catalog-driven solo screen now lists both; only Start constructs the run.
Neither maps, encounter Resources nor menu scene/Theme/focus files changed.

Required direction is blue Nao art/shared moves/naginata and higher movement
and attack speed. **Exact numbers are provisional:** Rin starts with 80 HP,
240 px/s, cadence ×1.25, Power 1, Recovery 0, pickup Reach 33; growth is +4 HP
and +1 px/s per level. Other starting fields are explicit. No gear is equipped
by default, and no automatic leveling is claimed. The controlled stats profile
is `defender.stats_rin` (Power .9, Recovery 3, Reach 43.5); the catalog authoring
fixture is `defender.catalog_fixture` with its own weapon. Neither supplies
shipped Rin's profile. Fixture endurance HP and zero enemy speed are setup only.

Edit `rin/defender.tres::data.stats.move_speed`, then start a fresh Rin run.
The trace is **saved pack → Catalog.resolve → Content.data(lineup Defender ID)
→ Participant.DefenderStatSources → the existing StatSet → legacy.control
→ that participant's actor.walk**. No calculator, reward or adapter edit is
needed. The `participants` fixture saves/reloads an alternate Rin Resource and
measures its authored movement/cadence/Recovery/Reach through actual consumers.
Active runs retain resolved snapshots. Required fields fail Catalog validation;
growth remains intentionally optional/partial, with no fallback starting values.

The 24×40 blue sprite is in `rin/art/rin.png`. Built-in imagegen produced the
palette variant from Nao; nearest-neighbor reduction restored the game frame
size. The pack [README](../game/packs/rosters/idols/defenders/rin/README.md)
records the prompt and asset workflow. Both characters use the same actor,
aim/facing, weapon and movement implementation. Custom Rin art remains later work.

## Runtime owners

`game/gameplay/defenders/participant.gd` owns one entrant's health, StatSet and
source binding, XP, aim/facing, swing and flash deadlines, input/work intent and
retained last position. KB-57 now owns its equipment instances and detached
starter/loadout projection. The controller
retains these records in **starting-lineup order for the entire run**. Devices
are separate controller-owned LocalInput adapters keyed by slot. Characters,
participant IDs, entity IDs and local devices are different identities.

`run_controller.gd::_enter_tree` composes a record and physical actor for every
resolved lineup entry. `_ensure_context` assigns context-issued participant IDs,
entity IDs and P1 onward at Start. Additional DEBUG seats find clear nearby
footprints using existing map validation; the first authored spawn is unchanged.
All Defenders in one run share its physics world. Separate runs still need
separate World2D instances, as supplied by KB-41's Fixture.

`remove_participant_actor(id, disconnected)` removes the physical actor without
releasing health or stats. The actor's `tree_exiting` handler retires its entity
ID, captures its last position and clears its held/work state, including for
external physical removal. Setting disconnected freezes permanent contributions
on **the same StatSet**. Temporary sources remain under their status owner's
original expiry schedule. Connected nonphysical participants can still receive
progression source changes. Neither removal path renumbers anyone, changes the
frozen lineup/mode/difficulty, creates drops or admits a returning spectator.
There is no mid-run participant join/reclaim API.

One evaluator (`StatSet`) and one Defender/Runner current-HP writer
(`HealthState`) remain. Actor accessors reference retained state. Only run/service
shutdown releases participant stats/health; repeated shutdown is inert. Health
is disconnected before stats close. The production KB-51 status service now owns
expiry, including retained temporary Luck in the normal expiry phase. The old
controlled status timer probe is removed; Stats and Participant introduce no
status timers. See [KB-51 handoff](KB-51-handoff.md).

## Commands and actual callers

`legacy.control` addresses the participant's own EntityId and requires exactly:
`direction: Vector2` (length ≤1), `aim: Vector2` (unit length), `repair: bool`,
`sample_tick: int`. Context membership/ownership/value checks precede service
lifecycle/schema/freshness validation. Future and repeated/older samples are
rejected; the provisional input-age allowance is 15 authority ticks (250 ms).
Missing samples never repeat committed movement; held work/velocity clears when
stale. This is an adapter expiry allowance, not a chosen network latency policy.
The narrow `legacy.move` tooling operation still accepts direction only, through
the same movement/stat path. Live local adapters submit complete control samples.
KB-84 must derive the acting participant from an authenticated seat/connection;
accepting a caller-supplied participant ID is not transport authentication.

Local input ownership is explicit: `bind_local_input` rejects duplicate keyboard
or pad assignments; `unbind_local_input` permits a controlled remote-command
sender. Default controlled multi-seat launch uses keyboard/mouse/E for P1,
pad device 0 for P2, pad 1 for P3, etc. Solo retains automatic pad adoption and
its accepted reconnect behavior. A multi-seat pad cannot silently claim another
pad's seat. Device loss clears only its adapter/intent, keeps the participant
connected, and is distinct from round departure. Application focus loss clears
local seats; controlled remote samples use their own expiry.

`set_participant_menu_open` clears only that seat. The primary menu pauses solo;
multiplayer continues, preserving other seats' movement. Movement still commits
in commands before expiry. Recovery, nearest living Defender targeting, crowd
contact/yield, automatic attacks, pickup claims and maintenance iterate explicit
participants/actors. Defender layer 4 is separate from solid layer 1 and Runner
layer 2; runners collide with both while Defenders keep normal speed through
crowds. Contact timers are keyed by Defender **EntityId serial**, one dictionary
per enemy; another Defender/enemy can hit immediately despite flash or building
melee. Rebuilding plans against every living Defender and Runner footprint.
Fixed damage formulas are unchanged. Defender swing/hit/contact/collection/work
semantic events identify their participant, including duplicate Naos.

`context.read_model(&"legacy").participants` is a detached value array including
removed/disconnected starters, IDs (serials in this context), stable round/slot,
Defender ID, connected/physical/active flags, position/aim/XP, health, effective
stats/permanent Luck, loadout, weapon cadence/deadline and work. Consumers pair
serials with their context scope. Existing top-level fields project the primary
seat. HUD HP/XP now consume that projection; health bars/labels, occlusion
warnings, swing rendering and pickup flights support all physical Defenders.
`player`, `controls` and controller repair properties remain primary-seat
conveniences for accepted solo/diagnostic callers; they store no duplicate state.

## Scope retained by other owners

| Owner | Remaining work |
| --- | --- |
| KB-55 | Broader device/menu/remote integration and human keyboard + multiple-controller validation. The delivered command/binding/crowd slice does not close the whole ticket. |
| KB-56, KB-49/50 | Death/rescue/lives/elimination/revival orchestration, generalized health/attribution/metrics. Zero-HP actors are inactive; this slice exposes physical removal, without inventing revival transitions or fallen poses. The prototype ends a wipe in outcome. |
| KB-48 | Combat scaling/mitigation/critical/Marked/Luck formulas and existing blocker. |
| KB-51/52/53 | KB-51 production status stacking/expiry/gates/read models are accepted and Done; named effects/cooldown/spread policies stay open. Tests use the real run owner. |
| KB-63 | Team Luck averaging/drop/loot policy using all retained starting contributions. No second Luck calculator is added. |
| KB-64/65 | Shared hundredth XP, magnets, thresholds/banked offers. Current pickup awards are collector-local; independent XP storage and retention are implemented. |
| KB-57/59, KB-66/67 | Full loadouts/gear effects and building stats/activities/repair effectiveness. Existing source ports and safe reconstruction remain. |
| KB-83/84/85/86 | Session/transport/authentication, lobbies, local-party/device setup and spectator/rejoin UI. Ordinary Multiplayer remains unavailable. |
| KB-69/70/71, KB-73/74/75/77/79/80/81/82 | Lifecycle/results/metrics/richer presentation and the remaining combined milestone; no capacity or balance claim. |

## Reproduction

1. F5 → Single Player → either accepted map → **Rin** → Start. Move/aim,
   observe the blue sprite/shared naginata, pause/resume, return to selection.
   Rin/map/seed remain selected, and selecting a different pick creates nothing
   until Start. Nao is still available.
2. Main → side DEBUG → **Participants / Nao + Rin** or **Participants / two Naos**.
   P1 uses WASD/mouse/E; P2 uses pad **device 0**, sticks and RB/R1. These controlled
   lineups use the accepted default Crosswalk map and its ordinary waves, physics,
   combat, pickups and maintenance. Difficulty execution remains KB-69.
   Move/aim independently; pause P1 and continue P2. DEBUG is a controlled launch,
   not a multiplayer lobby or two-client session.
3. Diagnostic Pause → **Disconnect P2 (retain participant state)**. P2's actor
   disappears; P1 retains P1. The diagnostic log prints the retained participant
   read model. Return to DEBUG, relaunch and repeat. Return to ordinary solo and
   verify the retained draft and fresh stats.
4. For actual hardware validation, record build/map/seed, device IDs and display.
   Unplug/reconnect P2's pad; P1 must continue and P2 stays the same participant.
   Full human/device/network validation remains unrun here.

## Verification

The session design scan reported **no changes since last scan**, separately from
the **unreviewed wider baseline pending review**. Relevant Defender/Idol profiles,
progression/Luck, combat/contact, building work, entry, lobby numbers and departure
requirements were reconciled with the implementation and owner table above.
`tools/ticket check KB-54`, `KB-55`, `KB-28` reported no changed/missing references.
No edits to design/, hash refresh or whole-baseline review acknowledgement.

Actual final command counts/logs are recorded on [KB-54](../tickets/history/KB-54.md#verification).
`tools/game-test participants` uses KB-41 builders to cover same-run duplicate
and mixed participants, three-seat bindings, owned/stale commands, health/XP/
loadout/aim/cadence/contribution independence, real hits and collection, contact
pairs, nearest living targets, simultaneous maintenance/safe rebuild, external
and explicit removal, stable gaps, retained permanent/temporary Luck with status
expiry, concurrent-world isolation, solo pause and repeated/reentrant teardown.
It additionally saves/reloads pack-only Rin edits and ordinary Start selection.
Graphical mode asserts blue Rin pixels in solo and red/blue actors together,
then refreshes views after primary actor removal. Captures live under
`build/kb54-graphics/` (ignored).

Preliminary failures were fixed: a native-method naming conflict and inferred
Variant type during import; pre-Start drawing before IDs existed; crowd setup
inside the east wall; and a controlled cadence assertion that assumed ideal
rational division for 1.4. The authoring fixture now uses exactly representable
1.5, while retaining the accepted `ceil(base / effective cadence)` calculator.
The first full runs also exposed the sprite catalog test's old 16-frame count; it now checks 17 frames and Rin/Nao frame geometry. Those failing runs are not passing verification. Automated keyboard/gamepad and
remote commands are **simulated**; Xvfb/Mesa graphics do not establish human or
physical-device usability. No actual network clients or capacity measurement ran.

Final results: **25/25 clean** (`build/test-logs/tmppxif8930`), **22/22 without
playtests** (`build/test-logs/tmph0n_spwd`), **7/7 graphical**
(`build/kb54-graphics/`) and final focused **3/3**
(`build/test-logs/tmpb14r94ig`). Ticket validation: **88 records OK**;
`git diff --check` passed. Participant/solo/UI graphical checks were repeated after
final DEBUG map/wave wiring. These are scripted/simulated checks; all remaining
hardware/network/human and domain ownership limits above still apply.


## Loadout integration (KB-57, user-accepted and Done)

Each retained participant now projects the run-owned production loadout instead
of retaining a mutable starter Resource. Its effective slots, fixed equipment
levels and source handles remain independent after physical removal. Disconnect
freezes permanent equipment changes, while the accepted status owner continues
original temporary expiry. The old source-adapter equipment metadata/ports are
removed. Existing source-isolation tests use explicitly controlled raw StatSet
contributions; `loadouts` adds real acquisition/upgrades/removal/retained gear.
See [KB-57 handoff](KB-57-handoff.md) for actual results and remaining KB-58/59/65
ownership. KB-54 and its delivered adjacent KB-55 slice remain accepted and Done;
no broader KB-55/28 acceptance is claimed.
