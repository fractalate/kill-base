# KB-57 loadouts / adjacent stat-only KB-59 integration

**User-accepted and Done on 2026-12-23.** KB-29/58/59 remain
open; this delivers only the necessary stat-gear slice of KB-59. KB-51 remains
accepted and Done, as do KB-54 and its delivered adjacent KB-55 slice,
KB-25/45/46/47, KB-72/42/43/44 and KB-24. Broader KB-55/28 criteria remain open.
Accepted solo entry, DEBUG separation, menu organization and UI authoring are
preserved. No design/, map, geometry, encounter, contact, spawn, repair/rebuild,
health/death/revival or named-status rules were changed.

## Owners and authoring

- [`loadouts.gd`](../game/gameplay/equipment/loadouts.gd) is bound once per run,
  keyed by retained participant identity. It alone owns equipment instances,
  levels, revisions and equipment StatSet source handles. `Participant.weapon`
  and its loadout model are detached views. No mutable starter Resource remains
  on the participant. Actor removal retains the same loadout and StatSet.
- [`definition.gd`](../game/gameplay/equipment/definition.gd) defines complete
  fixed levels and machine-readable effects; MeleeWeapon adds the sweep sprite
  and read-only legacy numeric properties. Catalog snapshots/validates the whole
  sequence, and Content reconstructs detached definitions. No live Resource
  mutation or generated upgrade formula is used.
- Removed `DefenderStatSources.set_equipment/remove_equipment` and its parallel
  ID/level/slot metadata. That adapter now binds growth/profile/solo only.
  Equipment uses existing `StatSet.ModifierSource.replace_modifiers/remove`.
  `StatSet.create_source` accepts validated initial modifiers to publish one
  change, avoiding an empty transient source. Its pure `preview_modifiers` uses
  the same evaluator as application, including bounds/rounding. HealthState and
  StatusRuntime remain the existing exclusive owners.
- Read the [in-project schema/API guide](../game/gameplay/equipment/README.md)
  for required fields, exact command payloads, rejection codes/policies and
  ownership. `loadouts` read models are keyed by participant slot; the accepted
  `legacy.participants[].loadout` and top-level projection combine profile/level
  with equipment/tracks. Equipment is keyed by definition ID, not the old
  arbitrary stat-source slot labels. Values and previews contain no handles.

All numeric weapon values now belong to `steps`; level 1 is acquisition.
`maximum_level` includes that acquisition level and must equal the entry count.
Gear requires complete `modifiers` arrays; weapons also require the complete
supported `weapon` record. Unknown fields, missing values, invalid bounds,
triggers and patterns reject before Start. Optional `associated_defender` is
validated metadata only; it never restricts the frozen shared pools.

Edit a pack's `steps[index]`, save, and Start a fresh run. Each step replaces
its whole prior contribution, rather than adding to it. The saved/reloaded
controlled authoring check changes Wi-Fi level 2 to +27 Reach and another
weapon's level 2 to reach 70/damage 37; previews and application consume those
values, and later Resource/read-model edits cannot change the frozen run.

## Authored-value traces

These are **provisional shipped tuning**, not final balance:

| Definition / level | Authored values | Actual consumer |
| --- | --- | --- |
| Naginata 1 → 2 → 3 | reach 52 → 64 → 64, arc 120 → 120 → 140, damage 30 → 36 → 42, interval 42 → 42 → 36 ticks | Frozen steps → loadout current level → detached `Participant.weapon` → `PrototypeRules._attacks` → existing `Attacks.swept` and HealthState damage. Test target outside level-1 reach stays at 200 HP, then falls to 164 and 122. |
| Portable Wi-Fi 1 → 2 → 3 | +10 → +20 → +30 flat pickup Reach | Frozen steps → one owned modifier handle → StatSet → actual `Drops.collect` via rewards phase. Nao Reach 33 → 43 → 53 → 63; at 48 px, XP and BP remain at level 1, collect at level 2, remain again after removal. Weapon reach stays 52 until a weapon upgrade. |
| Canned Coffee 1 → 2 → 3 | +10% → +20% → +30% Attack Speed | Same source/evaluator → `attack_interval_ticks` → actual starter swing deadlines. Nao's 42-tick base becomes `ceil(42/1.3)=33`; removal restores multiplier 1. An existing deadline is retained; only newly formed swings use new cadence. |

Both gear IDs are explicit in Urban Japan's eligible pool; no gear starts
equipped. Canned Coffee is a stat-only example, not Rin's movement-triggered
Rehearsal Sneakers. No new damage scaling/critical/mitigation formula is implied.
The old Stats DEBUG HP/Reach values live in controlled
`tests/fixtures/equipment/health_wifi.tres` (+10/+25 HP then +20/+50 HP), distinct
from shipped Wi-Fi. Its demo acquires then upgrades through the production owner.
Controlled slot profiles use 1/1 versus 2/2, not assigned shipped Defender bonuses.

## Validation, capacity and lifetime

Acquisition/upgrade/removal use the existing authority command boundary.
Requests include definition ID, loadout revision, stat revision, current level
and participant-local instance. Revisions prevent stale preview application,
including a capacity/status/stat change; instance prevents removal/reacquisition
aliasing. Missing/extra/wrong fields, foreign membership/run, duplicate,
ineligible, unowned, stale, frozen, full-track and max-level requests reject
without equipment/stat/counter/event changes. Upgrades replace one source and
retain their instance/slot. Maxed entries leave the legal candidate projection.
KB-65 still owns offer generation, outstanding offers, entitlement and fallback.

Capacity uses effective `weapon_slots` and `gear_slots` independently. **Chosen
capacity-change policy:** retain equipment/contributions when capacity falls,
report `over_capacity`, and block new acquisitions in that track until used is
below effective capacity. Existing upgrades and explicit removals remain legal.
No equipment is discarded or automatically exchanged. Source-expiry fixtures
verify this against the normal status expiry phase. This engineering policy is
explicitly recorded for design review; it is not finalized loadout balance.

The frozen full roster/pools include unpicked starter weapons and associated
gear, identically in solo/multiplayer. Installed but ineligible gear remains
unavailable; later installations never expand the frozen run. Duplicate Naos
have independent instances/levels/handles. Equipment survives physical removal;
connected nonphysical participants may progress. Disconnect freezes permanent
changes and retains Luck while temporary status Luck expires on its original
deadline. No departure/death equipment drops are introduced.

Shutdown revokes equipment before closing participant health/stats. Repeated
shutdown is inert; callbacks may shut down/remove/disconnect during a commit.
The commit is visible at the single stat notification, nested mutation rejects,
and no source can be republished after shutdown. Closed owners return empty
models. There are no new timers or authority phases. Solo pause and multiplayer
menus retain their accepted behavior.

## DEBUG reproduction

1. F5 → side DEBUG → **Loadouts / acquire, upgrade and remove** (seed 57,
   controlled no-enemy Nao/Rin lineup). Diagnostic Pause → **Cycle equipment**.
   P1 acquires Wi-Fi and coffee; P2 remains independent with empty gear.
   XP/BP tokens 40 px away collect using actual expanded Reach.
2. Invoke the action twice more. Gear advances through levels 2/3; P1 naginata
   upgrades to reach 64/damage 36, then arc 140/damage 42/interval 36.
   The console prints exact previews/effective stat deltas and both loadouts.
   Newly formed attacks use changed range/cadence; P2 keeps her starter.
3. Invoke again to remove both gear contributions. Reach/cadence stats return to
   base; the upgraded weapon stays level 3. Repeat the four-action cycle: no
   duplicate sources, extra weapon upgrades or max-level failures accumulate.
4. Stats DEBUG → Toggle retains the accepted HP/growth/Recovery/status/Reach demo,
   now with real acquire/upgrade/removal. DEBUG actions resume before synchronous
   production commands, so solo pause is never bypassed. Ordinary Pause still
   has only its accepted controls. Multiplayer menus keep the run advancing.
5. Return to ordinary Single Player → retained map/Defender/seed → Start. Stats
   and loadout are fresh. Browsing still creates no run; only Start resolves it.
   No scene/Theme/focus/action authoring lists or menu folder organization changed.

## Design feedback and remaining ownership

Relevant KB-57/29 and KB-58/59 requirements, Defender shared pools/identity,
progression offer/max-level/Reach/Attack Speed/retained-Luck rules, gear proposals,
weapon pattern/animation and naginata requirements were reviewed against callers.
Scan `a67da332bd4dcb85c3ad0f9a3818f0bc154ac66faf004627803054498e6da782` reports no
changes since the previous scan; the wider baseline remains pending. No design/
edits, global review acknowledgement or digest refresh were made. Ticket checks
report no changed/missing active or parent references.

Design proposals: specify capacity loss behavior in progression's **What can
appear in an offer** (retain current equipment/block new acquisitions is now the
explicit implementation policy); assign final slot bonuses/maxima/sequences in
owning packs after playtesting. The gear list remains a pitch, so Wi-Fi/coffee
numbers are provisional; no movement/event trigger is inferred from a name.

KB-58 owns independent multiweapon deadlines, hit registries, projectiles,
burst/reverse patterns and attack snapshots. Acquired additional weapons have
instances/read models but are not independently scheduled yet. Only the current
starter uses the existing attack path; removing it stops that path without
promoting another weapon. Explicit removal is an internal/DEBUG integration
operation, not a new player-facing drop/sale flow. KB-59/50 own event triggers,
ancestry, cooldowns and attribution; new unsupported behavior fails validation.
Broader KB-29/58/59 acceptance remains open. KB-48, KB-52/53, KB-49/50/56,
KB-65, networking/lobbies/full progression retain their existing owners.

## Verification

Final results: **17/17 focused**, **27/27 clean**, **24/24 without playtests**,
**9/9 graphical**, **7/7 tool tests**; ticket validation **88 records OK** and
`git diff --check` passes. Godot `4.8.stable.official.6b1d9928d`. Clean logs:
`build/test-logs/tmp0_qfo8qs/`; no-playtests: `build/test-logs/tmpvhkfrqex/`;
focused: `build/test-logs/tmpg3cshqh8/`; graphical logs/captures:
`build/kb57-graphics/`. The upgraded-starter capture was inspected. Xvfb used
Mesa llvmpipe/OpenGL compatibility and Dummy audio, with VSync/optional DBus
messages. Initial resource-comment/untyped-fixture/inferred-type failures were
fixed and are documented separately from passing checks. Exact commands and
results are recorded on [KB-57](../tickets/history/KB-57.md#verification).
Automated commands and keyboard/gamepad inputs are **simulated**. Physical devices,
human editor/DEBUG usability, real clients, final tuning and horde capacity remain
unrun. The user accepted the implementation while reporting limited visible
difference: “well I don't really see anything different, but it seems to function. done.” This is not comprehensive manual/device validation.
