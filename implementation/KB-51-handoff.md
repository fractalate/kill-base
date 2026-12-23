# KB-51 status runtime handoff

**User-accepted and Done on 2026-12-23.** Parent KB-27 and KB-52/53 remain open.
The user reported limited manual testing and accepted the delivered work based on
the demonstrated behavior and verification. The two-Nao DEBUG menu behavior was
clarified and accepted as intentional multiplayer semantics; this is not a claim
of comprehensive physical-device testing.
KB-54 is Done, including its accepted adjacent KB-55 integration; broader KB-55
and KB-28 remain open. KB-25/45/46/47, KB-72/42/43/44 and KB-24 remain accepted.
Accepted KB-79 solo entry, KB-80 DEBUG separation, menu organization, Start-only
launch, retained drafts and independent scene/Theme/focus/flow authoring remain
intact. No design/, map, geometry, encounter or shipped tuning file was changed.

## Implementation and contracts

- [`definition.gd`](../game/gameplay/status/definition.gd) owns explicit eligibility,
  duration, stack limits, overflow, differing-strength, source-retirement and
  revocation policies. Empty policy fields reject. `errors()` supplies field
  diagnostics; invalid application preserves status/stat state and event history.
- [`runtime.gd`](../game/gameplay/status/runtime.gd) is the production RunService,
  composed once by `run_controller.gd::_ensure_context`, bound as `statuses`
  before the prototype bridge. It owns all status timers, groups, source/target
  handles and gate queries, with weak context/StatSet references and no actors.
- Read the [in-project authoring/API guide](../game/gameplay/status/README.md)
  for all required/optional fields, intentional defaults, limits and rejection
  semantics. Existing StatSet source handles remain the only modifier path;
  StatSet remains the one evaluator and HealthState the one Defender/Runner HP
  writer. BuildingState and safe reconstruction retain building HP/solidity.
- The controlled `stat_status_probe.gd` and its timer loop are removed.
  `status_fixture.gd` builds explicit fixture definitions and forwards applications
  to the production owner. Stats/participant tests and Stats DEBUG now use it.
  The Stats DEBUG definition is colocated at `debug/stats/status.tres`.

Independent strengths expire separately. Duration-only adds remaining duration
without increasing strength and explicitly rejects differing strengths. Combined
strength-and-duration retains every strength until its single final expiry.
Pickup/building bonuses share one group **by stat and Defender** across producer
and definition IDs, in either order. Flat and percentage contributions remain
separate StatSet stages but share expiry. Different stats/Defenders stay separate.
Two magnet copies are two applications; the focused test confirms +10% Attack
Speed with four seconds left plus two ten-second copies becomes **+30% for 24
remaining seconds**, then disappears entirely. This verifies the delivery seam;
a shipped magnet sweep/pickup catalog or building activity is not implemented.

Limits and differing-strength policies are mandatory, never generic named-effect
defaults. The controlled resources choose 16 contributions and a 36,000-tick
remaining-duration ceiling; Stats DEBUG chooses one 600-tick contribution.
Overflow rejects atomically. Explicit `-1` enables unlimited count; duration and
numeric input bounds still apply. Shared-timer revocation removes its entire
group; independent revocation removes one contribution. These policies must be
explicitly authored. No refresh, strongest-wins or stack replacement is selected.

## Ownership and phase boundaries

Defender status targets bind ParticipantIds and the retained StatSet, not physical
EntityIds. Actor removal captures position/clears intent and retires physics only.
Disconnect freezes permanent sources; temporary Luck still expires at its original
run tick. Explicit status revocation, producer retirement, target retirement and
run shutdown are separate operations. A retained participant can be queried after
actor removal; a retired status target rejects future use. IDs/handles never reuse
another target/run's authority. Sources retain value-only origin labels/roles even
when the producer retires. They don't retain a pickup/building/attacker Node.

Enemies register their EntityId/StatSet lazily through `enemy_status_target`, also
covering existing P03/KB-41 constructors; tree exit retires their target and scoped
entity. Buildings use site EntityIds for the run lifetime. A destroyed/rebuilding
site keeps its target; its existing standing check still controls operation.
Status shutdown precedes closing participant/enemy stats, and is idempotent.
Stat-change callbacks may shut down the run immediately; target/source retirement
during mutation is queued and drained at commit, preserving one-shot tree exit.
A removed enemy cannot leave a pending modifier or callback targeting a new actor.

The accepted phase list is unchanged. Command movement sees a modifier/restriction
on its expiry tick; expiry then removes it before enemy movement, Recovery,
automatic attacks, hit/contact resolution and building work. Solo pause stops all
ticks; multiplayer menus keep deadlines running. Queries/read models do no work.

Actual gate consumers are `legacy.control/move`, controller enemy movement,
`PrototypeRules._attacks` (Defender swings and turret attack/ability), enemy
building melee and `_contact`. Blocked actions don't spend attack/contact cooldowns.
Per-enemy/per-Defender contact cooldowns and normal forced crowd/rebuild displacement
are preserved. Controlled restrictions prove these consumers without choosing
Stun contact suppression, Chill transformation, Disruption or other named rules.

## Authoring trace and reproduction

All new numeric content is **controlled fixture data**, not provisional shipped
tuning. The existing shipped Nao/Rin/Runner/map/building packs are unchanged.
Edit `game/debug/status/pickup.tres::modifiers[0].value` (currently `.1`) and
`duration_ticks` (600). The live path is:

`owning DEBUG Resource → Runtime.apply detached definition → Defender stat group
→ one temporary StatSet source → StatSet.attack_interval_ticks →
PrototypeRules._attacks → that participant's actual next automatic swing`.

The building fixture authors `.2` and 900 ticks in its own neighboring Resource.
Tests observe Nao's 1.3 cadence and 33-tick interval and Rin's independent 1.5
cadence and 28-tick interval with the shared 42-tick naginata. A saved/reloaded
fixture Resource edit to `.15` also reaches the same evaluator. Active status
instances ignore later Resource or read-model edits. Missing policy/configuration
rejects with `invalid_definition` diagnostics. Future named content belongs in its
own pack with pre-Start validation in its producer/catalog owner.

1. F5 → side DEBUG → **Statuses / pickup + building stacking and gates** (seed 51,
   controlled Nao/Rin multiplayer, no enemies). Pause → **Cycle status fixture**.
   Nao receives +10% pickup plus +20% building; Rin receives only the building.
   Their actual automatic attack deadlines use the effective stats.
2. Invoke the diagnostic action again: Nao cannot move or automatically attack for
   180 ticks. Multiplayer menus keep authority advancing; Rin remains independent.
   This restriction is deliberately unnamed. The console prints effective cadence,
   move permission and group count; detached `statuses` read models expose deadlines.
3. Cycle again: explicit group revocation removes Nao's combined buff; Rin keeps
   hers. The independent restriction still expires on its own deadline. Returning
   to DEBUG shuts down the old runtime; ordinary Start creates clean participants.
4. Existing Stats DEBUG → Toggle stats fixture retains gear/growth/Recovery/Reach
   demonstration, now using `debug/stats/status.tres` through the production owner.
   Its 600-tick expiry and solo pause behavior remain. Ordinary Pause/menu scenes
   and static controls are unchanged.

## Design feedback and remaining owners

Reviewed relevant `status.md` Applying/Stacking/Open questions, progression Team
Luck/Temporary buffs and stacking examples, combat contact rules and building
activity/repair requirements against current callers. Scan
`a67da332bd4dcb85c3ad0f9a3818f0bc154ac66faf004627803054498e6da782` reports no changes
since last scan; the repository-wide baseline remains pending. No global review
acknowledgement was made. KB-51 check reports no changed/missing parent sources.

The status design's Open questions still needs named-effect caps, overflow,
differing-strength duration behavior, refresh/strongest-wins, cooldown scope and
spread cadence resolved by KB-52/53. The runtime requires explicit supported
policies and rejects incompatible group configuration rather than choosing one
by acquisition order. Proposed design edit: state source-retirement and explicit
combined-group revocation behavior alongside each authored named policy. The
current controlled resources explicitly retain bonuses after producer retirement
and revoke shared groups as a unit; this is not a universal named-effect decision.

| Owner | Remaining work |
| --- | --- |
| KB-52/53 | Named effects, application chances/cooldowns/spread, Chill/Freeze transformation and immunity, Stun contact decision, periodic damage, magnitudes/caps, Brittle/Marked/snapshot policies. Current restrictions are fixtures only. |
| KB-48/49/50 | Damage/defense/critical/Luck policy, attribution and health/death/revival orchestration. Existing health writers remain. |
| KB-63/64/65 | Team Luck evaluation, production loot/magnet delivery, XP/progression/offers. Retained permanent Luck and temporary expiry seam is ready. |
| KB-66/67 | Production building activities, target selection and specialization, building stat/cadence support; apply status bonuses through this owner and query ability gates. Existing turret ability gate is live; dynamic building Stats is still deferred. |
| KB-55/28, KB-56/84–86 | Remaining device/remote behavior, lifecycle, networking/lobbies. Accepted participant/command slice preserved. |
| KB-74/79/80 | Richer status presentation, broader menu integration and human/device validation. Accepted solo/DEBUG/UI slice preserved. |

## Verification

Final verification on 2026-12-23: **26/26 clean** (`build/test-logs/tmpjsoilaug/`),
**23/23 without playtests** (`build/test-logs/tmpsqtd_z77/`), **8/8 graphical**
(`build/kb51-graphics/`), **5/5 focused** plus **2/2 final ownership guards**.
Godot is `4.8.stable.official.6b1d9928d`; ticket validation reports **88 records OK**
and `git diff --check` passes. The new capture was inspected. Detailed commands,
intermediate failed checks/corrections and final logs are recorded on
[KB-51](../tickets/history/KB-51.md#verification).
`tools/game-test status_runtime stats_pipeline participants` is the focused entry.
`status_runtime` uses KB-41's real context/clock/command/physics fixtures for all
three timelines, magnet-copy arithmetic, mixed producers/operations, authored
round trips, gate consumers and expiry tick behavior, invalid atomicity, source/
status/target removal, retained participants, two Naos/Nao-Rin, concurrent runs,
solo pause/multiplayer menus, weak stale handles and repeated/reentrant teardown.
Graphics additionally asserts both actors' painted pixels while statuses are active.
All automated keyboard/pad/command inputs are **simulated**. Physical devices,
human editor usability, networking, final balance and horde capacity remain unrun.


## Loadout integration after status acceptance (KB-57)

KB-57 composes the equipment owner alongside this accepted runtime, using
permanent StatSet handles. No status lifecycle, stacking, gate or named policy
changed. Its real gear fixtures retain permanent Luck through disconnect while
temporary Luck expires here; temporary effective slot bonuses also expire here,
with equipment retained by the explicit loadout capacity policy. The old Stats
DEBUG equipment injection now uses production acquisition/upgrades/removal,
while its accepted status Resource/expiry remain intact. See
[KB-57 handoff](KB-57-handoff.md) for checks and traces; KB-51 remains Done.
