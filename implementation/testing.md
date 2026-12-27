# Game fixtures and measurements

## Ordinary Options (KB-79)

`tools/game-test --list options` discovers `options_ui`. It exercises the ordinary
main → Options journey using actual GUI dispatch with simulated keyboard/text,
controller and mouse, Save/Cancel/Escape/B, invalid-name/storage/uncertain-commit
feedback, recovery/rejected loads, unrelated-field preservation, DEBUG isolation,
authored scene/Theme/focus edits and fresh Godot application processes. The
[profile contract](local-profiles.md#ordinary-options-kb-79) identifies the writer,
window behavior and field-to-consumer trace. Input is simulated; human acceptance
and physical-device validation are not implied. The user accepted this Options chunk
on 2026-12-26; that does not claim a physical-device test.

```sh
tools/game-test options_ui solo_entry ui_contract profile_ui
XDG_DATA_HOME="$PWD/build/options-graphics/userdata" KB_UI_CAPTURE_DIR="$PWD/build/options-graphics" xvfb-run -a build/godot --display-driver x11 --path game --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --script res://tests/integration/options_ui.gd
```

Graphical Options checks assert native fullscreen/windowed modes during Save and
fresh-process startup, plus painted layout bounds/nonoverlap. Simulated mouse
positions include the viewport's final transform for fullscreen letterboxing.
Subprocess checks run after GUI journeys to avoid native focus interference.
The final graphical run also used Openbox under Xvfb/Mesa. Detailed actual results
and remaining human validation are recorded on [KB-79](../tickets/history/KB-79.md).
Final clean import/main launch and **42/42** passed (`build/test-logs/tmp26fxows5`);
focused without optional playtests **4/4** (`build/test-logs/tmprpaw7ohg`);
graphical **5/5** (`build/options-graphics/*-final.log` plus `solo_entry.log`,
`ui_contract.log`, `local_menus.log`).

## Durable local profiles (KB-76)

`tools/game-test --list profile` discovers `profile_storage` and `profile_ui`.
The [profile contract](local-profiles.md) documents schema/API, local filesystem
and single-writer limits, migration/recovery precedence and authoring owners.
Storage checks use temporary paths, controlled purchases/receipts and genuinely
fresh/killed Godot processes. GUI checks enter the real main/DEBUG page with
simulated keyboard/controller/mouse input, save/reload/retry/recover, change a
saved scene/Theme/focus and an authored receipt value, and check gameplay/stat
isolation and cleanup. Actual device progression stays unchanged.

```sh
tools/game-test profile_storage profile_ui
tools/game-test --no-playtests profile_storage profile_ui solo_entry
KB_UI_CAPTURE_DIR="$PWD/build/kb76-graphics" xvfb-run -a build/godot --display-driver x11 --path game --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --script res://tests/integration/profile_ui.gd
```

2026-12-26: final clean import/launch and **41/41** checks passed
(`build/test-logs/tmpcnbgchdx/`); **3/3** focused checks without optional playtests
passed (`build/test-logs/tmpmmj7or_9/`). **5/5** graphical checks passed:
`profile_ui`, `solo_entry`, `ui_contract`, `local_menus`, `stats_pipeline`.
The profile GUI was repeated after its final status-navigation fix. Logs and
inspected captures are in `build/kb76-graphics/`. All automated input is
simulated; human playtest/physical controller validation remains pending on
[KB-76](../tickets/history/KB-76.md).

## Environment

Use **Godot 4.8 stable** (verified here with `4.8.stable.official.6b1d9928d`)
and Python 3. Both CLI tools accept `--godot /absolute/path/to/godot` or `GODOT`.
Otherwise they search `godot`, `godot4`, then the local `build/godot` executable.
Keep downloaded engines and generated logs under ignored `build/`.

Linux headless runs still need font support for the ordinary HUD/menu launch:
Fontconfig's shared library and at least one installed TrueType font. On this
Debian 13 environment these are `libfontconfig1` and `fonts-dejavu-core`.
`--headless` removes the display requirement; it does not remove font loading.
No runtime reads from `design/` are needed.

Graphical checks additionally need an X11/display service and compatible GL
drivers. This environment uses `xvfb`, `xauth`, `libgl1-mesa-dri` and `libglx-mesa0`
with software rendering. Godot also needs `libxcursor1`, `libxi6`,
`libxinerama1` and `libxkbcommon-x11-0` for X11. Use `--display-driver x11`
under Xvfb and probe one graphical script before launching the full matrix.
A real editor/display is also suitable. Graphics failure
is a separate unavailable/failed check, never a headless pass.

```sh
tools/game-test --list
tools/game-test content_catalog run_services system_fixtures geometry repairs rebuild horde
tools/game-test --clean
tools/game-test --no-playtests
```

The harness imports and launches the ordinary main scene before the selected
SceneTree scripts. `--clean` uses a temporary project without `.godot` caches;
`--no-playtests` also removes optional playtest files. `tests/support/` contains helpers (including subprocess entry scripts) and is
excluded from test discovery. Every harness invocation isolates application data
with a temporary `XDG_DATA_HOME`, including its ordinary main launch. The
`horde` entry uses 24 enemies and four measured ticks for a quick smoke check.

`crosswalk_variants` verifies the two shipped Crosswalks using KB-41's reusable
Fixture: independent B scene/count/profile save/reload, frozen map identity,
equal-difficulty solo/multiplayer resolution, restart and semantic spawn replay.
It runs ordinary authority through both first arrivals, then counts the complete
Stage schedule with production expiry/scheduler/world spawns and diagnostic
time jumps, omitting combat (A 100, B 150). These are spawn correctness checks,
not survival/balance evidence. `session` and `solo_entry` cover Start-only selection/return/reselection, including
simulated keyboard/controller input for B; P03 `menu` covers its DEBUG access;
`arbitrary_entries` checks a simultaneous ring against both shipped scenes.
See the [KB-44 handoff](KB-44-handoff.md) for manual authoring and pending normal
menu/network/results integration.

## UI authoring regression

`tools/game-test solo_entry ui_contract menu controls session` exercises KB-72’s authored
scene/Theme/action/flow boundary. `ui_contract` saves/reloads rearranged layout,
Theme and focus edits, deletes a control without editing flow/model/focus, changes
Back, verifies nonfatal/deduplicated warnings, repeats keyboard/pad open/close/map
reselection and checks subscriptions and identical authoritative traces
against KB-41’s Fixture. It runs without optional playtests. A graphical run also
asserts panel pixels, layout bounds/nonoverlap and can save captures using
`KB_UI_CAPTURE_DIR`. Input is simulated, not physical-device testing.
See [UI-authoring.md](UI-authoring.md) for exact edit files and the short manual
procedure, and [KB-72 handoff](KB-72-handoff.md) for normal/network migration.

## Reusable system fixtures

[`run_fixture.gd`](../game/tests/support/run_fixture.gd) serves isolated services
and real run scenes. `resolve(overrides, catalog)` validates and resolves through
the production catalog; `wave_configuration(waves, overrides)` creates separate
controlled setting/map definitions. These are test content, never shipped maps.
Configuration is final before the context/services or scene are constructed.

For a service, call `create_context(clock, random)` to inject an owned production
clock and named RNG streams, then bind the service with its real dependencies.
[`phase_probe.gd`](../game/tests/support/phase_probe.gd) is a synthetic service-port
probe; its counters do not implement burn, repair or voting gameplay rules.

For physics, `mount(root, presentation)` creates a separate SubViewport and
World2D per run, starts it and disables automatic stepping. `move_at(tick, intent)`
and `at(tick, service, operation, payload, entity)` copy commands into a script.
`step(count)` advances the authority with the same dispatcher and phase services;
live runs receive a neutral movement command when a script supplies none.
The fixture also refreshes attached views. Await `physics_frame` between scene
ticks when testing collision changes. Pure services can step without a SceneTree.

```gdscript
var fixture := Fixture.new(Fixture.wave_configuration([], {"seed": 41}))
var run := fixture.mount(root)
fixture.move_at(1, Vector2.RIGHT)
fixture.step()
await physics_frame
assert(fixture.completions[0].code == "accepted")
fixture.dispose()
```

`seed_stream(name, seed)` and `roll_state(name, state)` control individual named
streams; they never seed process-global randomness. Use these at a stopped tick
boundary. `events(since)` returns detached semantic envelopes with only the
process-local `run_id` removed. `expect_events(expected, since)` compares complete
sequence/tick/kind/data envelopes. Pixel diagnostics remain in the controller's
separate diagnostic array and are not compared. `completions` records ordered
sequence/tick/result/data. Always call idempotent `dispose()` to stop the context,
discard scripts, disconnect subscriptions and free the scene/viewport.

`actor_at(point, variant)` is explicit in-arena setup using production footprint
validation, followed by the ordinary Runner implementation; it returns a rejection
reason without creating an actor. It does not claim to test scheduled boundary
entry. The P03 fixture remains the source of routing/entry probes. Existing
`repairs`, `rebuild`, `content_catalog` and `run_services` checks now share builders
while preserving their behavior assertions. `system_fixtures` additionally checks
scripts, exact controlled rolls/events, pause, dependency ownership, distinct
physics worlds, restart and teardown with views still attached. Its P03 reuse is
conditional so removing optional playtests remains supported.

## Horde baseline

```sh
tools/horde-baseline --runs 1 --output build/baselines/one-run.json
tools/horde-baseline --runs 2 --output build/baselines/two-runs.json
```

Run measurements without competing tests/benchmarks. Defaults: seed 41 (second
run 42), 500 initial enemies and 500 controlled loose pickups per run, 30 warmup
ticks, then 180 measured ticks at the authority's 60 Hz logical rate. `--fixed-fps`
sets logical stepping, not a real-time performance guarantee. Each run gets a
different world, independent config/clock/RNG and one scripted Defender. Legal
24-pixel grid candidates are deterministically shuffled, excluding 128 pixels
around the Defender. Blocked candidates are counted; failure to place the entire
requested crowd fails the command. Four normal boundary schedules add an enemy
per approach at ticks 60, 120, 180 and so on (16 per approach total).

The initial crowd and Defender receive a controlled maximum-HP source and
**1,000,000 current HP** through `HealthState.reset_for_setup` to sustain the
experiment. KB-25 added that source so diagnostic setup obeys health bounds. This is controlled setup, not shipped tuning. All actors still move,
collide, target, attack and take damage through production rules. Ordinary
scheduled entrants retain authored HP. Pickups use the real collection service.
No human device is used. A stationary movement command and rotating aim drive
the one supported Defender; KB-54 owns additional live participants. Zero live
projectiles is explicit: the current core resolves turret hits immediately and
its visual beams are presentation effects. Rendering is detached for this report.

JSON reports include the full resolved configurations, seeds, engine version,
source fingerprint, hardware, CPU affinity/cgroup limits, counts, setup rejection
reasons, accepted/rejected scheduled entries, overdue backlog and future arrivals.
Rejected attempts are separate from backlog because the current scheduler consumes
a failed attempt rather than retrying it. Per-run and combined tick durations,
controller phase durations and counts report min/mean/p50/p95/max. Quantiles use
nearest rank. Tick timers cover command setup, dispatch, rules and synchronous
subscribers; phase timers cover controller callbacks (command dispatch itself is
outside the controller's `commands` callback). `elapsed_usec` additionally includes
count collection and physics-frame waits. Authority tick timing is not total
server throughput: engine frame/physics work is represented only in elapsed time.

Godot static-memory snapshots/peak and process RSS are distinct. RSS is a sampled
lower bound from `/proc/PID/status` every 50 ms, excludes the import process, and
is unavailable on other systems. Per-phase timers add instrumentation overhead.
No timing thresholds make this a flaky CI capacity test. Timing varies with host
load; the source fingerprint and configuration reproduce the workload.

Saved KB-41 measurements and interpretation live in
[`KB-41-baseline.md`](KB-41-baseline.md). Around 500 enemies and 4–8 participants
remain an engineering sizing proposal. These measurements establish neither
multiplayer capacity nor a deployment budget. DEBUG visual launch wiring belongs
to KB-80; this ticket adds CLI fixtures and no player-facing menu routes.

## Graphics and human checks

On a display (or Xvfb), run each P03 script separately, without `--headless`:

```sh
xvfb-run -a build/godot --path game --rendering-method gl_compatibility --script res://playtests/p03/tests/render.gd
xvfb-run -a build/godot --path game --rendering-method gl_compatibility --script res://playtests/p03/tests/entry.gd
xvfb-run -a build/godot --path game --rendering-method gl_compatibility --script res://playtests/p03/tests/menu.gd
```

`render` checks pixels, silhouettes, clipping and depth; `entry` checks incremental
boundary entry with normal/padded art; `menu` checks simulated control navigation.
These do not establish hardware input usability or readability in an actual horde.
For user validation, open the project in Godot, play the ordinary run, check menu
pause/resume, then open side DEBUG and use the P03 Behind the buildings probe for routing,
entry slices and turret rebuild. Report the build, seed, display and actual devices.
The DEBUG migration is described in [KB-79 handoff](KB-79-handoff.md); the
4–8 participant visual horde remains with its owner.

## Editor map fixtures

See [in-project map authoring help](../game/gameplay/maps/README.md) for editable
nodes, coordinate conventions and the frozen layout boundary.
`Fixture.map_configuration(scene, waves_or_encounters, overrides)` extends the KB-41 builder
with a supplied PackedScene, using the same detached setting/map IDs and catalog
validation. `wave_configuration` delegates to it with the shipped scene.
`tools/game-test map_authoring` saves/reloads a temporary edited scene and tests
fractional colliders/anchors, foundation sizes, placement references, live target
selection, collision/line blocking, safe reconstruction, isolated restart and
pre-Start validation errors. Shipped content is unchanged by this fixture.


## Encounter resource fixtures

`tools/game-test encounter_authoring` saves and reloads temporary `MapEncounters`
and `MapDefinition` resources, then checks exact dispatch ticks/approaches/counts in a
real run, solo pause, deterministic restart, frozen source isolation, final-wave
metadata with and without a controlled boss, and pre-Start resource/property
errors. A blocked larger continuation footprint and an on-screen footprint use
the production shared entry validator. The boss is controlled test content, not a
new shipped enemy. Runtime Stage victory and difficulty/continuation execution
remain with KB-69/70.

`Fixture.map_configuration` accepts either a typed MapEncounters or the existing
array of tick/approach/enemy-alias/count/spacing dictionaries. `encounters_for` adapts
those small controlled arrays into typed resources with fixture-only finale and
continuation data, so Catalog remains the sole authored schedule validator. Empty
arrays disable Stage and default the fixture to Endless; an explicit Stage
request still fails preflight without finale/continuation data. See the
[in-project help](../game/gameplay/maps/README.md#editing-encounters) for the schema
and reproducible Inspector edits. Headless round trips do not establish human
editor usability; that remains a user validation step.


## Arbitrary and programmatic entries

`tools/game-test arbitrary_entries` uses KB-41's Fixture.map_configuration with
both clear controlled geometry and the real Crosswalk geometry. It checks a
32-enemy simultaneous ring of outside origins with no named entries, movement
inward and restoration of both corner boundary colliders, custom named diagonal
points, saved program resources, time-varying angles, seeded two-run replay,
pause, runtime rejection and reentrant shutdown. A live blocker added after
preflight is respected. Under a graphical display it additionally compares the
corner entrant's clipped painted pixels with registered art. Example:

```sh
xvfb-run -a build/godot --path game --rendering-method gl_compatibility --audio-driver Dummy --script res://tests/integration/arbitrary_entries.gd
```

The real schema is in [code editing and generated entries](../game/gameplay/maps/README.md#code-editing-and-generated-entries).
Resource/script paths and parameter values are frozen; EntryProgram instances
and their world bindings belong only to a run. Compass IDs are convenience names,
with no fixed directional set. `MapEncounter.approach` and EntryPoint.entry_id
replace the former lane field; fixture arrays/events now use `approach` too.
Zero spacing is valid for a simultaneous burst. Deferred KB-69/70 lifecycle work
still does not execute continuation or apply difficulty profiles.


## Solo entry / DEBUG checks (KB-79/80)

`tools/game-test solo_entry ui_contract menu controls session crosswalk_variants run_services system_fixtures`
checks the ordinary entry and debug separation. Fresh startup has no run actor or
preview context. Only Start resolves/constructs ordinary gameplay. Retained draft
choices and the Configure seed transaction survive Back, pause/defeat return and
repeated entry/exit. Controlled catalog variants cover multiple and single choices;
production now includes shipped Nao and Rin (KB-54). Saved scene-only Start deletion and rearrangement
remain independent of the flow, generated lists, Theme and focus.

`solo_entry` graphically checks all new screens, the side DEBUG position,
nonoverlap and panel pixels, and saves captures with `KB_UI_CAPTURE_DIR`.
For authoritative movement trace comparisons use `--fixed-fps 60` in graphical
`ui_contract` too: its controlled `move_and_slide` commands run outside engine
physics callbacks and otherwise inherit variable frame delta. This is a fixture
clock requirement, not a hardware throughput or deterministic-network claim.

```sh
xvfb-run -a build/godot --path game --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --script res://tests/integration/solo_entry.gd
xvfb-run -a build/godot --path game --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --script res://tests/integration/ui_contract.gd
```

`tools/game-test --no-playtests` removes the optional playtests from a fresh copy.
The optional system fixture remains available from DEBUG; an additional copy with
both `playtests/` and `debug/` removed verifies zero optional module dependencies
for main launch and ordinary solo tests. No physical device input is claimed.


## Stats pipeline (KB-25/45/46/47)

`tools/game-test stats_pipeline` uses KB-41 builders and the actual catalog,
command dispatcher, actors, attacks, health transactions and pickup service.
It checks complete pack profiles, scoped values without fallbacks, pack-only
live authoring, deterministic stages/bounds/precision; source replacement, revocation
and alias isolation; growth/equipment/solo/temporary/building contributions;
retained permanent Luck with status-owned expiry; concurrent runs; measured
Nao/controlled-Rin movement and swings; HP clamps/Recovery versus healing;
Reach collection and unchanged weapon geometry; pause and repeated teardown.
The alternate `defender.stats_rin` profile, gear tuning, solo profile and status
definitions are fixtures. Status ownership now uses the production KB-51 runtime;
the parallel timer probe is removed. Shipped Rin has separate pack tuning.
See [the handoff](KB-25-handoff.md) for exact values, ownership and reproduction.

Optional side DEBUG → Stats fixture offers **Toggle stats fixture** in diagnostic
Pause. It reuses those services, has no enemies, and shows real HP/Recovery,
movement/cadence and pickup effects. Ordinary menus/maps/Start behavior is intact.
Inventory/Store/progression values remain controlled; its statuses now use the
production runtime and a colocated authored Resource, without a second simulation.

```sh
tools/game-test stats_pipeline controls combat repairs rebuild run_contracts run_services
xvfb-run -a build/godot --display-driver x11 --path game --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --script res://tests/integration/stats_pipeline.gd
tools/game-test --clean
tools/game-test --no-playtests
```

Graphical regressions also include `solo_entry`, `ui_contract` and P03
`render`/`entry`/`menu`. All input remains simulated; software rendering does not
establish physical-device usability. No new horde capacity measurement is claimed.


The stats architecture revision moves all actor starting values into their pack
`data.stats`, keeps growth optional/partial and removes reward-owned pickup radius.
Shared definitions use named unit/bound/rounding fields without defaults.
`create_source` / `replace_modifiers` expose ownership explicitly; equipment
identity/level is explicit and cleared source slots are removed. Catalog reports
resource/field errors for missing starting values and old actor hp/speed fields.
The mounted alternate profile now also proves pack-owned Recovery and Reach.


## Participants and shipped Rin (KB-54 / adjacent KB-55)

`tools/game-test input_authority participants controls geometry runners` checks
KB-55's authority/device fixes as well as the existing crowd, contact, boundary
and foundation behavior. `input_authority` drives keyboard/two pads/two remote
participants in one production run, including a secondary participant's menu,
per-seat disconnect/reconnect and remote actions during authority focus loss.
It checks discarded previous-device holds, inactive-pad loss during keyboard
work, packet bursts sharing one movement budget (including `legacy.move`),
ownership/invalid/future rejection without consuming valid samples, exact
15/16-tick expiry, continued independent remote input and repeated teardown.
All inputs are simulated; remote commands enter the production command seam
without a transport. Physical controllers and authenticated clients remain
manual/network-owner validation. See [KB-55](../tickets/history/KB-55.md#authority-and-device-fixes-2026-12-26)
for actual results and the brief DEBUG reproduction.

`tools/game-test local_menus` covers the menu-routing failure reported in the
user's physical-device playtest. It launches through Main/DEBUG, then sends
Esc/Start, arrows/D-pad/sticks, accept, cancel and mouse clicks through the real
input and GUI pipeline. Each of keyboard/two controller seats opens its own menu;
other devices cannot navigate/activate/close it or change hints, but their actors
retain full-speed movement, aim and work. It checks owner-only resume/return,
neutral owner intent after resume, an unassigned pad, pad reconnection, authority
continuity and teardown. Graphical runs capture `local-menu-p1.png` through
`local-menu-p3.png` under `KB_UI_CAPTURE_DIR`. Inputs in this regression are
simulated. The user accepted the corrected physical-device journey on 2026-12-26
with "looks good" after the requested Esc/Start retest in both directions.

`tools/game-test participants` extends KB-41's same production-backed fixtures.
It verifies two Naos and Nao/Rin in the same World2D, distinct identities and
independent health/XP/loadout/contributions/aim/movement/cadence; owned commands,
three local seats with simulated keyboard/two pads, controlled remote commands
and stale expiry; per-enemy/per-Defender contact, nearest living targeting,
real attacks/pickups, simultaneous repairs and clearing all Defenders on rebuild.
It removes actors explicitly and externally, preserving stable P-number gaps,
health/XP/stats and frozen permanent Luck while a status service expires temporary
Luck. Concurrent runs, solo pause after removal, repeated/reentrant shutdown,
pack-only saved Rin authoring and ordinary Rin Start/retained drafts are covered.

Fixture `command`/`at` accept a final participant index (default 0);
`move_at(tick, direction, participant_index)` samples current adapter aim/work,
and `control_at(tick, participant_index, direction, aim, repair)` supplies exact
controlled values. `step` supplies ordinary input only for local seats without
scripted commands. Neutral/default samples are per participant. No game rules
are reimplemented by these helpers. Endurance HP/zero-speed enemies in the crowd
comparison are controlled setup, not shipped tuning or capacity evidence.

```sh
tools/game-test participants stats_pipeline content_catalog controls combat repairs rebuild run_contracts run_services session solo_entry ui_contract system_fixtures geometry runners
KB_UI_CAPTURE_DIR="$PWD/build/kb54-graphics" xvfb-run -a build/godot --display-driver x11 --path game --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --script res://tests/integration/participants.gd
tools/game-test --clean
tools/game-test --no-playtests
```

Graphical participants additionally checks actual blue pixels in solo, red Nao
and blue Rin together, and view refresh after primary removal. Repeat the six
stats/solo/UI/P03 graphical regressions above. All device/remote samples are
simulated. Manual hardware, real clients, full revival, shared precise XP and
team Luck/drop behavior retain the owners in [KB-54 handoff](KB-54-handoff.md).
The historical horde CLI still drives one Defender per run; no new multi-actor
capacity or balance baseline is claimed.


## Status runtime (KB-51)

`tools/game-test status_runtime stats_pipeline participants` checks production
stacking/expiry and migration from the removed status timer probe. The focused
fixture covers independent +20% strengths, duration-only strength preservation,
combined strength/duration, +30% Attack Speed for 24 remaining seconds after two
magnet copies, both pickup/building orders, teammate isolation and mixed stat
operations. It verifies authored save/reload and frozen snapshots, exact expiry
boundaries, command movement before expiry, real move/automatic attack/enemy
contact/building ability gates, existing pair cooldowns, atomic invalid data/cap
rejection, explicit status/source/target removal, retained temporary Luck,
permanent Luck freeze, two Naos/Nao-Rin, concurrent worlds, solo pause versus
multiplayer menus and repeated/reentrant teardown (including actor removal from a
stat callback). `status_fixture.gd` builds data only; no fixture owns timers.

```sh
tools/game-test status_runtime stats_pipeline participants run_services run_contracts controls combat repairs rebuild solo_entry ui_contract system_fixtures
xvfb-run -a build/godot --display-driver x11 --path game --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --script res://tests/integration/status_runtime.gd
tools/game-test --clean
tools/game-test --no-playtests
```

Graphics checks also run stats/participants/solo_entry/ui_contract and P03
render/entry/menu. `KB_UI_CAPTURE_DIR` saves `status-buffs-restriction.png` and
existing captures; the status check asserts both painted actors with active
statuses. Inputs are scripted/simulated, not physical-device validation. Read
[KB-51 handoff](KB-51-handoff.md) for policy fields, controlled authored values,
DEBUG steps, actual results and remaining ownership. No named-effect balance,
networking or new horde capacity result is implied.


KB-51 final verification (2026-12-23): **26/26 clean**, **23/23 without playtests**,
**8/8 graphical**, **5/5 focused** and **2/2 final ownership guards**. Logs and
intermediate corrections are in [KB-51 Verification](../tickets/history/KB-51.md#verification).
The status capture was inspected; automated device events remain simulated.


## Loadouts and stat gear (KB-57 / adjacent KB-59)

`tools/game-test loadouts` uses KB-41's real contexts, final catalog-resolved
configs, commands, actors and isolated World2D spaces. It checks Nao/Nao and
Nao/Rin independence; separate tracks; configured 1/1 versus 2/2 Defender slots;
unpicked full-roster gear/starter eligibility and exclusion of installed but
ineligible gear; explicit capacity loss with retained over-capacity items; exact
authored/effective previews; same-instance/source upgrades and maxima; detached
read models and saved/reloaded authoring; invalid/stale/duplicate/full/frozen
atomicity; actual XP/BP Reach, Attack Speed swing deadlines and starter range/
damage upgrades; retained/disconnected gear/permanent Luck and status expiry;
concurrent runs, clean restart, solo pause/multiplayer menus and repeated/reentrant
teardown. It repeats the optional production loadout DEBUG demonstration.

```sh
tools/game-test loadouts status_runtime stats_pipeline participants content_catalog controls combat repairs rebuild run_contracts run_services solo_entry ui_contract system_fixtures geometry runners session
KB_UI_CAPTURE_DIR="$PWD/build/kb57-graphics" xvfb-run -a build/godot --display-driver x11 --path game --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --script res://tests/integration/loadouts.gd
tools/game-test --clean
tools/game-test --no-playtests
```

Graphical regressions include status_runtime, stats_pipeline, participants,
solo_entry, ui_contract and P03 render/entry/menu. The loadout capture is
`loadout-upgraded-starter.png`. All input is simulated. See
[KB-57 handoff](KB-57-handoff.md) and its ticket for actual results/limits, authored
values, DEBUG reproduction and remaining KB-58/59/65 ownership. This is not a
multiweapon, unsupported pickup-class, event-trigger, network or balance claim.


KB-57 final verification (2026-12-23): **27/27 clean**, **24/24 without playtests**,
**9/9 graphical**, **17/17 focused**, **7/7 tool tests**. Logs and corrected
intermediate failures are recorded in [KB-57 Verification](../tickets/history/KB-57.md#verification).
The final capture was inspected; all device events remain simulated.

## Damage and health (KB-48 / KB-49)

`tools/game-test combat_pipeline` uses KB-41 builders and the production catalog,
loadouts, calculator, combat gateway and existing HP owners. It checks critical
boundaries through high tiers, the 30 physical + 10 fire examples, independent
Power/Mind/defenses, zero-base Luck versus Marked, fractional total rounding,
invalid/nonfinite input and numeric overflow. Service fixtures check one RNG draw,
shared target samples, detached/source-stat snapshots, source removal, actual
versus attempted/overkill loss, concurrent lethal and duplicate delivery, building
damage/reconstruction, per-Defender contact versus projectiles/protection,
isolated runs, pause and repeated/reentrant cleanup.

The optional DEBUG Combat probe uses a controlled authored mixed weapon and
production transactions; its panel and health bars show actual results. Graphical
coverage asserts panel pixels/bounds and saves `combat-mixed-critical.png` under
`KB_UI_CAPTURE_DIR`. The DEBUG choice scene has local compact sizing so adding
the probe preserves the tested viewport bounds without changing menu flow/focus.
See the [combat contract](../game/gameplay/combat/README.md) for APIs/authoring and
[KB-48 verification](../tickets/history/KB-48.md#verification) for actual logs,
corrected failures and acceptance. KB-53 named Marked and physical-device/balance
checks remain separate.

## Combat, equipment, enemies and waves batch

`tools/game-test casualties weapon_patterns gear_triggers enemy_targets wave_runtime core_wreck battle_debug`
checks the six-ticket batch through KB-41 builders and production owners.
Casualties covers passable corpses, once-only rewards, independent chain fuses,
player/team Luck and 65 effects spilling across a 64-effect tick budget. Weapons
cover moving/overlapping independent patterns, sweep and per-projectile hit
registries, piercing/cover, reverse upgrades, pause and dependency-scope rejection.
Gear covers finite echo ancestry, original-source removal, temporary StatusRuntime
expiry/removal, all registered pickup-class Reach and personal ownership. Enemy
queries cover current function tags, fixed/lost assignments, priority/stable ties
and rank independence. Waves cover frozen scaling, actual-lineup hunters,
carryover, repeated escalation and semantic replay. Core and battle probes add
real rendering and physical-world passage checks.

Run the full `tools/game-test --clean` and `--no-playtests` after focused checks.
Graphical regressions include the earlier ten-script matrix plus `core_wreck`
and `battle_debug`. `KB_UI_CAPTURE_DIR` receives Core captures at both resolutions
and `battle-weapons.png`, `battle-chain.png`, `battle-core.png`. The optional root
`debug/` and `playtests/` can both be removed; ordinary launch and core fixtures
retain no dependencies on them. Only the root modules are removed, preserving
the authored DEBUG menu scenes under presentation.

All devices/remote samples remain simulated. Fixture tuning is separate from
release balance and the KB-81 catalog. Pickup effect selection/XP sharing,
revival and full outcome/vote/network flows retain their owning tickets. Detailed
actual logs, corrected failures and delegated approval are recorded in
[KB-50 Verification](../tickets/history/KB-50.md#verification).


## Building maintenance and upgrades (KB-66 / KB-67)

`tools/game-test building_maintenance building_ui repairs rebuild combat_pipeline
solo_entry local_menus` verifies stable authored IDs across geometry edits,
Resource save/reload/preflight, serial BP race/tie order, concurrent repairs,
exclusive upgrade holds, paid pending choice retention/takeover, actual turret
packets/cadence and enemy function queries, stat maxima, safe multi-actor rebuild,
Core gating, pause/isolation and reentrant teardown. `building_ui` exercises real
DEBUG entry, F/LB and E/RB samples, owner-only GUI with another seat moving,
knockback dismissal, pending destruction/rebuild/departure and queued pad choice.

Run graphical `building_ui` under the documented Xvfb/GL environment with
`KB_UI_CAPTURE_DIR` to check pixels, control bounds/nonoverlap and save
`building-paid-choice.png` / `building-debug-core-loss.png`. Repeat `local_menus`,
`participants`, `stats_pipeline`, `solo_entry`, `ui_contract`, `status_runtime` and
P03 render/entry/menu regressions, then the clean suite. Final actual results and
logs live on KB-66/67. Inputs are simulated; human/device checks remain validation.
[The building contract](../game/gameplay/buildings/README.md) contains field
semantics, separate controlled/provisional tuning and the short human trial.

KB-66/67 graphical verification (2026-12-26): all **10** checks above passed,
including focused render/UI repeats after correcting Core-label/rubble overlap.
Logs and captures: `build/kb66-67-graphics/`; failed/corrected intermediate runs
are retained on [KB-66](../tickets/history/KB-66.md#verification).

Final clean import/main launch/full suite after the display correction: **39/39**,
`build/test-logs/tmpigfk25wd`. Both tickets were user-accepted on 2026-12-26.

Clean run without optional playtests also passed **36/36**:
`build/test-logs/tmp8nptvt9y` (58.1 seconds). Ticket validation: **88 records OK**;
`git diff --check` passes. Human/hardware and real-client/network checks remain
unrun; automatic inputs are explicitly simulated.


KB-67 charge-feedback playtest fix (2026-12-26): `building_ui` now samples the
painted charge bar at 50%, exercises release/knockback reset and completion, and
charges both shipped turrets to 90/180 ticks through actual keyboard/pad adapters.
Graphical building_ui/render/local_menus pass; captures and logs live in
`build/kb67-charge-graphics/`. The first pixel check's float-versus-framebuffer
precision mismatch was corrected. Device input is simulated; human testing remains pending. Full final
verification is recorded on [KB-67](../tickets/history/KB-67.md#playtest-feedback--upgrade-charge-visibility-2026-12-26).

Charge-feedback fix final clean import/launch/full suite: **39/39 passed**,
`build/test-logs/tmpxt7ecizo` (64.5 seconds). Final graphical charge capture and
pixel/reset checks: `build/kb67-charge-graphics/building_ui-final.log`; P03 render
and local_menus also pass. The user accepted the charge feedback on 2026-12-26; later interface refinement belongs to KB-74.


## Burning, Chill and Freeze (KB-52)

`tools/game-test named_effects` discovers the service and UI checks. They use the
production status/Stats/Combat/casualty owners for explicit rules, eligibility
before RNG, independent source/target/effect cooldowns, the 5/10/5 burn timeline,
final endpoint pulses, source/actor removal, once-only lethal attribution, captured
Freeze at 3–13 seconds, ignored late Chill, real automatic attacks/contact, role/
geometry checks, both frozen run options, direct building contact with one/both
groups eligible, upgraded building guns, pause, reentrant teardown and two runs.
The authored Resource save/reload test changes burn damage and observes actual HP.
The UI check simulates keyboard, pad and mouse through Configure Apply/Cancel/Back,
Start, authored-control removal and both optional DEBUG demonstrations. Graphics
also asserts visible orange/ice pixels and can save captures with
`KB_UI_CAPTURE_DIR`, using the X11 command pattern above and
`res://tests/integration/named_effects_ui.gd`.

Final verification on 2026-12-27: **44/44** clean tests, fresh import and ordinary
launch (`build/test-logs/tmp8h90hp5v/`); **10/10** graphical checks in
`build/kb52-graphics/*-final.log` (named effects UI, solo entry, UI contract,
Options, status runtime, stats, participants, Combat, loadouts and building UI).
The final captures were inspected. Tests use Godot 4.8 stable.

For optional-content removal, copy the project in isolation and remove only the
root `debug/` and `playtests/` folders; keep `presentation/ui/menus/debug/`, which
contains shared entry scenes. Import, ordinary launch and **40/40 runnable core
checks passed** (`build/kb52-no-optional/build/test-logs/tmpfj201834/`). The generic
`status_runtime` asset fixture loads Resources from the removed DEBUG folder and
was explicitly omitted in that copy; the absent real building-demo subtest reports
its skip while retaining the building UI's production tests. The ordinary clean
suite includes all of those fixtures. Inputs are simulated; physical devices,
human playtesting, networking and large burning-horde capacity remain unrun.
Full discoveries/corrections and the brief manual playtest are on KB-52.
