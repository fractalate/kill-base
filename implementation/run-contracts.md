# Run contracts (KB-38, KB-39, KB-40, KB-41)

Start here when changing run ownership. The executable seam is
[`run_context.gd`](../game/core/session/run_context.gd); the focused fixture is
[`run_contracts.gd`](../game/tests/integration/run_contracts.gd).
This describes the current boundary and the contracts for subsequent extractions.

## Dependencies and lifecycle

```mermaid
flowchart LR
    Authored[Authored Resources / catalog] --> Config[Frozen RunConfig]
    Config --> Context[RunContext: one run lifetime]
    Input[Local input / network session adapter] --> Command[ID + value command]
    Command --> Context
    Context --> Validation[Authority / membership / ownership / payload validation]
    Validation --> Services[Owning service]
    Services --> Results[CommandResult / semantic events / read models]
    Results --> Views[HUD / map presentation / local receipt consumer]
    Services --> Physics[Run-owned Godot physics nodes]
```

1. Resolve content, freeze a configuration, then create a context at Start.
   `RunConfig.errors()` checks the envelope; `Catalog.configuration_errors()`
   checks authored types, references, complete rosters and explicit pools.
   `Catalog.resolve()` returns a detached config containing concrete definition
   snapshots, or null on errors. Resolve before constructing the scene.
2. The context issues participant IDs from the starting lineup. No join method
   exists after Start. Disconnect, death and spectator membership never edit the
   lineup. Those live states belong to the participant/session services.
3. Construct services with explicit dependencies, bind each service once, and
   register their entity/attack lifetimes. A service cannot be shared by contexts.
   Services do not retain a strong context reference. A constructor may receive
   narrow dependency objects or a callable/weak reference with matching teardown.
4. Adapters submit commands; owning services alone mutate their data. Clients,
   HUDs, input devices and lobby hosts do not become simulation authorities.
5. Stop admission before teardown. `shutdown()` closes the boundary first,
   shuts services down in reverse binding order, clears registries and is
   idempotent. Owners cancel timers, disconnect subscriptions, release callbacks
   and free/remove actors. Releasing the scene closes its context. Restart uses
   a new context and new IDs; persistent device data stays outside it.

`RunContext` is RefCounted and requires explicit `shutdown()`; its scene owner
calls it on `_exit_tree`. Pure fixtures call it themselves. A context has no HUD,
input device, texture or scene-tree dependency.

## Identity and values

[`ids.gd`](../game/core/session/ids.gd) distinguishes ParticipantId (starting
round identity), EntityId (one actor/building/pickup lifetime), AttackId (one
attack's shared critical sample/attribution) and EventId (one semantic emission).
Each value has `run_id` and `serial`; compare with `same()`, never object identity
or an unscoped integer. Registries reject unknown and retired entity/attack IDs.
Event sequences and issuance counters belong to their context, not global state.

The current run key is Godot's process-local ObjectID of the context. It is not a
saved-run identity or a network authentication credential. KB-84 must encode the
authority-assigned scope/serial/domain and resolve it through the authority's
registry, with a server/session epoch for stale traffic across process restarts.
Trusted transport adapters derive the acting participant from the authenticated
connection/local seat; they must never trust an arbitrary participant in a packet.

Authored content IDs are strings. Definitions contain configuration and art
metadata only: no current HP, cooldowns, live actor references, inventory or RNG state.
`Catalog` snapshots authored definitions at construction; its public accessors
return copies. `Content.new(resolved_config)` builds a run's detached geometry,
Defender and starting weapon. `Content.prototype()` is a compatibility factory
for an independent default view, never a mutable global selection. Contracts
use deep value copies. Authored HP is a maximum, never current actor health.
GDScript backing fields prefixed `_` are private by convention; callers use the
public accessors. Do not mutate backing dictionaries or authored Resources.

`RunConfig` explicitly captures game version, setting/map IDs, seed, `play_mode`
(`solo`/`multiplayer`), `run_type` (`stage`/`endless`), `difficulty_count`, the
starting slot/Defender lineup, modifiers and every eligible content pool:
rosters, Defenders, weapons, gear, enemies and buildings. An empty pool means
empty, never “all installed.” Its source and returned containers are detached.
Capacity, connected count, difficulty and lineup size are separate concepts.
Shared-screen guests use multiplayer rules; an override never changes those
rules or grants solo store bonuses. Keep Fighting reuses the same configuration.
Selection/catalog resolution must include unpicked eligible roster members.
Do not infer offer pools from current participants or silently add later packs.

## Commands and service ports

`Command(run_id, participant_id, service, operation, payload, entity_id?, attack_id?)`
addresses a named service and optional runtime IDs. Payloads contain only finite
scalar values, Vector2/Rect2 (including integer variants), arrays and dictionaries
with string keys. No NodePath, Node, Resource, Callable, RID or other live handle
crosses the boundary. Values containing IDs use explicit typed envelope fields;
future multi-target commands should add typed ID fields rather than hide objects
inside payload dictionaries. String content IDs are resolved by owning services.

Validation order is closed run → authority → run scope → participant membership
→ value payload → entity membership/ownership → attack membership/source → service.
The service then validates operation, exact payload schema, permission, lifecycle,
range, affordability and other current rules before changing anything. Shared
entities have no participant owner; their service decides the allowed actions.
Even an ID belonging to this run does not authorize every operation on it.

`CommandResult` contains `accepted`, a stable `code`, detached value `data`,
plus authority `tick` and command admission `sequence`.
Boundary rejection codes are `run_closed`, `not_authority`, `wrong_run`,
`unknown_participant`, `invalid_payload`, `unknown_entity`, `entity_not_owned`,
`unknown_attack`, `attack_source_mismatch` and `unknown_service`. Services add
specific codes such as `unsupported_operation`, `invalid_target` and
`invalid_direction`. Rejection must not change state or emit a success event.
An accepted command means its service committed the operation. It does not
promise a subsequent attack hit or a future building task completed.

[`run_service.gd`](../game/core/session/run_service.gd) provides
`execute(Command) -> CommandResult`, `advance_phase(phase, tick, delta)`,
`read_model() -> Dictionary` and `shutdown()`. Returned models/results are
values. Gameplay adapters call `enqueue()`, which copies the command and returns
an admission sequence, not an acceptance. At the next unpaused authority tick,
commands execute in admission order against current membership/state, then
`command_completed(sequence, result)` reports the outcome. Commands enqueued by
callbacks wait for the next tick. `submit()` is a synchronous tooling port: it
drains older queued commands before its own and returns its result. Reentrant
synchronous submissions return `command_phase_closed`; paused solo submissions
return `run_paused`. Neither means that a gameplay operation committed.

`RunEvent` exposes a scoped `id: EventId`, `tick`, `kind` and detached `data`.
`event_emitted` delivers it to views; `events_after(sequence)` returns detached
value envelopes (`run_id`, `sequence`, `tick`, `kind`, `data`). Event numbering
is independent of participant/entity issuance and belongs to one run. The
prototype reports spawn, swing/fire, applied health changes, deaths, collections,
repairs, Core loss and settled defeat. Its diagnostic `run.events` array remains
for P01/P03 tooling; pixel visibility diagnostics never enter semantic events.
Future services add typed identity fields when needed. Consumers use EventId
for idempotence; live-run persistence/event sourcing and exact cross-platform
physics replay are not requirements.

## State owners and extraction ports

Each row identifies one writer for each mutable datum. Other systems query or
request changes. A service may own several cohesive state objects; extraction
does not require a new class for each row or field.

| State | Current owner | Destination service inputs → outputs | Ticket |
| --- | --- | --- | --- |
| Frozen selections/pools | Catalog → resolved RunConfig → per-run Content view | Catalog resolves definition IDs → immutable definitions/config | KB-39 |
| Membership, IDs, bound service lifetimes | RunContext | Starting lineup, entity/attack registration → scoped IDs, validation | KB-38 |
| Tick, seed/RNG, spawn schedule, serials, diagnostic arrays, defeat | RunContext owns clock/RNG/dispatcher/events; Schedule owns prepared spawn queue; controller owns prototype serials/diagnostics | Clock/dispatcher/WaveDirector/Lifecycle: config, commands, settled casualties → ticks, events, outcome | KB-40, KB-69, KB-71 |
| Device, held keys/sticks/mouse, focus/menu state | LocalInput; controller focus/menu; RunMenu navigation | Input/session adapter: local events/connection → ID/value commands | KB-54, KB-79, KB-84 |
| Defender effective stats/current HP; XP, hit flash, aim/facing/physics position | Retained Participant owns StatSet/HealthState and nonphysical fields; its Defender owns physics | Participant/Health/Loadout/Stat services: IDs, intent, modifiers → state snapshots and damage/attack requests | KB-45, KB-49, KB-54 |
| Weapon deadlines, active swings/projectiles/areas and trigger ancestry | WeaponRuntime; Participant.swing_ready is the starter facade | Loadout instance/step, effective cadence, aim → independent attacks/prepared hits/read-only visuals | KB-58/59 |
| Runner effective stats/current HP; navigation, entry, contact/melee timers, physics position | Per-actor StatSet + HealthState; EnemyState owns frozen assignment/current target; Runner owns motion/contact timers | TargetQuery reads current participant/building records; no damage aggro or rank-specific evaluator | KB-60 |
| Building HP/lifecycle, markers, solids, geometry/routes caches | World.BuildingState; World owns physical/cached representation | Building/MapRoot: frozen scene placement IDs/Rect2 footprints, damage/action results → operational state, geometry changes | KB-42, KB-66 |
| BP | Team balance | TeamWallet: serial credit/payment requests → accepted/rejected balance changes | KB-66 |
| Repair target/time/origin/block flag, turret timers | PrototypeRules writes per-participant work and controller turret timers | BuildingAction/Attack service: actor intent, clock, wallet, geometry → work state/payment/attacks | KB-58, KB-66 |
| Drops and pickup serials | Drops | Pickup/XP/Offer: deaths, eligibility, claim order, frozen lineup → exclusive claims, hundredth XP, banked offers | KB-64, KB-65 |
| Status timers/stack groups/action gates | Run-owned StatusRuntime, temporary StatSet handles, retained Participant or entity targets | Eligible explicit definitions/source and target handles → detached status views/capability queries; no stats/HUD timer | KB-51 |
| Attack identity/sample, damage snapshots and health transactions | Run-owned Combat gateway delegates HP storage to HealthState/BuildingState | IDs, explicit damage/stats → prepared hits and applied/overkill results | KB-48/49 |
| Death receipts, delayed hostile effects and reward delivery | Casualties commits per entity lifetime; Drops consumes receipts once | Lethal health result → immediate collision removal, detached attribution/Luck, bounded due effects and clear/outcome barriers | KB-50 |
| Gear event counters/cooldowns and owned temporary effects | GearRuntime; existing Loadouts/StatSet/StatusRuntime retain levels/stats/expiry | Validated trigger and domain event → attributed delayed repeat or owned status; ancestry prevents recursion | KB-59 |
| Beams/flights/flash/draw caches, sprite images, HUD labels | CombatDisplay, Standing, SpriteCatalog, HUD | Presentation: read models/events → visuals; never a gameplay mutation owner | KB-40, KB-72 |
| P01 setup and P03 pending actions/scenario flags/images | Optional scenario modules under the run | Debug adapter: explicit fixture setup/actions → same production services | KB-80 |
| Local Gems/store/Generation/receipts; connections/host/votes/metrics | Future owning services; not yet implemented | LocalProfile/Session/Ballot/Metrics: results/commands → durable receipts, membership, ballots, counters | KB-71, KB-73, KB-76, KB-78, KB-83 |

## Tick-phase contract

Concrete service dependencies expose readonly `owner_run_id`. Casualties,
WeaponRuntime and GearRuntime validate dependency scope before a successful bind;
failed binding adds no subscription or replacement participant timer owner.

The implemented 60 Hz authority clock advances only through `context.step()`.
It and `RandomStreams` can be injected into the context and claim one owner;
services receive explicit dependencies. Named deterministic streams are
`waves`, `combat`, `drops` and `offers`; `cosmetic` has a separate fixed salt.
Drawing or requesting an unrelated stream cannot consume gameplay draws.
The current wave scheduler uses `waves`; later combat/drop/offer services use
their reserved streams. There are no wall-clock gameplay timers.

Services receive these ordered phase names:

1. `commands`: serial validation and committed operations, including movement
   input in the existing prototype adapter. Claims/payments share this ordering.
2. `expiry`: expire timed effects; the prototype also dispatches due arrivals
   here, before movement and targeting.
3. `movement_targeting`: move actors, update targets and geometry.
4. `attacks_hits`: form attacks from a snapshot, then settle hits/contact.
5. `deaths_rewards`: settle casualties, drops, collections and credits.
6. `building_work`: apply repair increments after rewards; safe rebuild pushes
   can cause normal contact before outcome settlement.
7. `outcome`: evaluate wipe/clear/continuation after the preceding effects.

The prototype's defeat is now evaluated after the whole tick, rather than
inside an individual contact hit. Later lifecycle services implement stage
clear/continuation and revival. Solo pause stops every phase/timer, including
repair progress. Inputs are cleared at menu transitions; work rechecks held
input/range on resumption. Multiplayer menus keep the authority advancing.
Difficulty and the original lineup remain fixed through departures.

WeaponRuntime prepares all equipped patterns through the existing `attacks_hits`
bridge before serial damage settlement. Gear completions may queue delayed
ancestry-bounded repeats; they cannot recurse into the current hit batch.
Casualties drains `deaths_rewards` and late repair-contact deaths before outcome,
with a shared per-tick effect budget. Future Stage clear uses `blocks_clear()`;
elapsed finale time and a dead boss do not grant victory.

Live authoring/API contracts: [combat](../game/gameplay/combat/README.md),
[equipment](../game/gameplay/equipment/README.md),
[enemy targets](../game/gameplay/enemies/README.md) and
[encounters](../game/gameplay/maps/README.md#editing-encounters).

## Prototype migration and verification

[`legacy_run_adapter.gd`](../game/core/session/legacy_run_adapter.gd) holds a
weak controller reference, validates `legacy.move`, and bridges phase callbacks.
[`prototype_rules.gd`](../game/core/simulation/prototype_rules.gd) owns the
existing attack/hit, repair, casualty/reward and defeat calculations during the
service migration. The controller assembles the run and orchestrates phases.
There is one production implementation, also used by the fixtures. Remaining
controller fields and direct diagnostic mutation ports are transitional state
for the later domain tickets, not a second gameplay implementation.

The normal menu resolves an explicit curated scenario from `setting.tres`.
Every pack has a definition kind; art-only shuriken/enemy drawings keep their
IDs and paths but cannot masquerade as implemented equipment/enemies. Weapon level sequences remain editor-editable in their pack Resources;
`MeleeWeapon` numeric properties now read the authoritative level step. Bad definitions/reference or
pool errors produce a scrollable pre-Start file/field error screen. Neither
catalog nor simulation reads `design/` at runtime.

For a custom run, construct a draft `RunConfig`, inspect
`catalog.configuration_errors(draft)`, call `catalog.resolve(draft)`, and assign
the result to `run.configuration` before adding the scene to the tree. Set
`run.presentation_enabled = false` before entry for authority-only operation.
It removes the HUD/standing/effect nodes before readiness and never constructs
the lazy sprite catalog or loads textures. Entry checks use footprints and
optional declared frame bounds (`FrameGeometry`); painted-pixel visibility and
occlusion live in presentation. With views attached, CombatDisplay subscribes
to semantic events. Physics and headless execution use the same rules.

Concurrent physics runs need separate Godot `World2D` spaces, e.g. one
`SubViewport` with its own `world_2d = World2D.new()` for each run. The live
catalog fixture exercises two such worlds, movement, damage, BP spending and
restart isolation. This is a local isolation seam, not a new multiplayer server
or a deployment decision. KB-54 now supports every resolved starting participant
in the same world, including duplicate Naos and shipped Rin. The separate
catalog alternate (`defender.catalog_fixture`) remains controlled authoring
content. Both accepted Crosswalk maps and shipped Rin have their own pack data;
full party/lobby/network entry, domain services and wave scaling retain their
owners. The historical horde CLI continues to drive one actor per run.

Shutdown closes admission, stops the clock, discards pending commands, shuts
services down, removes physics actors and clears view/result subscriptions and
registries. Restart constructs a new context with a new scope and fresh streams.

Run `tools/game-test content_catalog run_services repairs session` for the new
catalog, dispatcher, timer, replay and ordinary adapter checks. Run
`tools/game-test --clean` for a fresh import/launch and all checks. The P03
`render`, `entry` and `menu` scripts also run with an actual graphics display;
headless render checks alone do not exercise their pixel assertions. Actual
verification and remaining user validation are recorded in
[KB-39](../tickets/history/KB-39.md) and [KB-40](../tickets/history/KB-40.md).

KB-41's [fixture/environment guide](testing.md) centralizes engine/font/display
setup, reusable builders, scripted commands and controlled RNG/event assertions.
Use `tools/game-test system_fixtures horde` for focused support/smoke checks and
`tools/horde-baseline --runs 1` / `--runs 2` for measured production-core loads.
Every physical fixture owns a separate World2D. Initial horde HP/token setup is
controlled and reported; the benchmark does not implement alternate gameplay
rules or represent unsupported participants/projectiles. DEBUG visual wiring
remains with KB-80. See [KB-41](../tickets/history/KB-41.md) for verification and
remaining user validation.

## Editable map boundary (KB-42)

`MapDefinition.scene` references editor-native nodes under `MapRoot`. Catalog
captures them into value-only `data.layout` and frees the temporary scene before
resolving RunConfig. Initial placements reference building IDs, so each instance's
geometry, HP, sprites and turret parameters follow that placement's definition.
All runtime ground sites use `Rect2` keys; integer rounding is restricted to paint
and pixel inspection. Foundations retain their own sizes and off-map extents.
See [map authoring help](../game/gameplay/maps/README.md) for the schema and
KB-43/44 handoff. No authoring Node or Resource crosses the RunConfig boundary.


## Effective stats and health (KB-25)

The [stats handoff](KB-25-handoff.md) is the current implementation contract for
`StatSet`, owned contribution handles, units/stages/bounds, permanent Luck,
maximum-HP changes and Recovery. `legacy.move`, weapon/Runner cadence, pickup
collection and the HUD consume these effective values. Current Defender/Runner
HP has one writer, `HealthState`; the KB-49 gateway adopts its transaction seam.
Building health remains with `BuildingState` and safe reconstruction; dynamic
building strength/maxima and repair effects remain KB-66 work. KB-48's explicitly
approved provisional formulas and the live transaction API are documented in
the [combat contract](../game/gameplay/combat/README.md).

The detached `legacy` model now includes `stats`, `health`, `loadout` and
`weapon` (independent range, effective interval and next deadline). XP/BP remain
separate. Stats holds no expiry schedule; KB-51 owns timed removal. Participant
retention is implemented by KB-54's Participant owner; team Luck averaging/drop
policy remains KB-63. Disconnect uses `freeze_permanent()` and retains the same
stat set after actor removal, while the status owner expires temporary sources. Source creation uses frozen play mode.
Movement still commits in commands before expiry; Recovery, attack formation
and pickup collection see the later effective values in their existing phases.


Actor pack `data.stats` is now the sole starting-value authority. The shared
StatSet schema has named unit/minimum/maximum/rounding rules and no base defaults;
only authored actor keys are calculated. Catalog requires complete Defender and
current enemy-consumer profiles, rejecting legacy actor hp/speed fields.
`DefenderStatSources` binds profile/growth/solo contributions; the run-owned
loadout now owns equipment instances and StatSet handles (KB-57). Cleared
contributions disappear. Growth remains optional/partial.


## Retained participants and controls (KB-54 / adjacent KB-55)

See [KB-54 handoff](KB-54-handoff.md) for current owner APIs, reproduction,
provisional tuning, validation results and the precise remaining ticket scope.
The controller composes one retained `Participant` and physical `Defender` per
resolved lineup entry. Start issues participant/entity IDs and stable P-numbers.
Character choice, connection, local input binding and physical lifetime are
independent. Tree removal retires the EntityId and actor reference only; run
shutdown releases stats/health. Disconnect additionally freezes permanent sources.
Neither path changes the starting denominator/mode/difficulty or admits a return.

`legacy.control` consumes the own-entity command schema `{direction, aim, repair,
sample_tick}`. Direction has length ≤1 and aim is unit length. Unknown/inactive
participants, foreign/retired entities, invalid payloads and stale/future/repeated
samples are rejected before mutation. The current provisional input-age allowance
is 15 authority ticks. Missing commands do not repeat committed movement; stale
held work/velocity clears. At most one valid movement/control command per
participant applies in an authority tick. The first valid command uses that
tick's budget; additional fresh samples return `input_already_applied` without
changing position, aim, held actions or the last accepted sample number.
`legacy.move` remains the direction-only tooling port through the same
movement/stat consumer and shares that budget. Rebinding never resets it.
Trusted local/transport adapters must
bind the authenticated sender's participant; the ID alone is not authentication.

Application focus loss clears only locally bound participants, including their
velocity and unfinished work; remote commands continue on the same authority.
A participant menu or active pad loss clears only that participant's intent.
The entry flow identifies the participant from the opening event and passes that
ID to `set_menu_open`; its GUI ownership boundary is documented in
[UI-authoring.md](UI-authoring.md). Other local seats continue sending gameplay
input while their events are kept out of that menu's GUI focus/activation.
Keyboard/mouse and pad switches discard the previous device's held input, so
switching back requires fresh input. Losing a pad while keyboard/mouse is active
preserves keyboard movement/work. Pad loss retains round identity and binding;
it does not perform a network departure or admit a returning participant.

Movement, aim, Recovery, nearest living targeting, crowd yield/contact, swings,
pickup claims, work/rebuild and settled-wipe queries now use explicit participant/
actor collections. Per-enemy contact deadlines are keyed by Defender EntityId,
independently of building melee and flash. Rebuild clears all living Defenders
and Runners. Defender-derived swing/hit/contact/collection/work events include
participant serials, scoped by their event envelope's run ID. No KB-48 formula
changes or second stat/health writer are introduced.

`legacy.participants` is a detached array of all retained starters, including
removed/disconnected records, stable round numbers, IDs/flags, position/aim/XP,
health/stats/permanent Luck/loadout/weapon/work. Existing top-level fields project
the primary seat; HUD HP/XP consumes that model. Primary `player`, `controls` and
repair properties remain conveniences for the accepted solo/diagnostic callers.
`Content.defender/weapon` likewise describes the first selected seat, never the
profile/starter source for additional seats. Actual per-seat composition resolves
each lineup entry's own Defender/weapon from the frozen content records.

Input adapters belong to the controller, separately from retained participants.
Explicit binding rejects duplicate keyboard/pad ownership. A local menu/device
loss clears only its seat; application focus loss clears local held input.
Multiplayer menus leave authority/other seats running, even with one survivor;
solo pause freezes all phases/status expiry. Ordinary selection gains Rin;
multiple actors are launched only by resolved controlled DEBUG lineups. Networking,
full party/lobby/menu entry, revival, shared precise XP and team Luck/drop policy
remain with their existing owners rather than being inferred from these seams.


## Status ownership (KB-51)

See [KB-51 handoff](KB-51-handoff.md) and the
[in-project contract](../game/gameplay/status/README.md). Each run composes one
`StatusRuntime`, bound as `statuses`, with weak context/stat dependencies and
scoped opaque source, target and status handles. Internal producers submit
explicit definitions, not client-authored handles or mutable renderer timers.
`legacy` includes its detached status read model; the service can also be queried
directly. Status mutation is not exposed as a network command.

Defender targets use retained ParticipantIds/StatSets. Physical actor removal
retains statuses; disconnect freezes permanent sources without changing temporary
expiry. Status revocation, source retirement, target retirement and run shutdown
are distinct. Entity target retirement clears enemy modifiers/gates; building
site targets survive destruction/rebuild and continue to respect standing checks.
Shutdown revokes statuses before stat/health owners close. Callback-triggered
retirement is queued during mutations; shutdown closes immediately and repeatedly.

All expiry is in the existing `expiry` phase. Commands still commit movement
first, followed by expiry and the unchanged targeting/attack/reward/work phases.
Capability gates affect actual Defender/enemy movement, automatic attacks, enemy
contact and turret ability operation. Blocked actions do not spend cooldowns.
The old stat status probe is removed; KB-41 fixtures and Stats/participant DEBUG
paths now call the same production owner. Named behavior, application rolls/
cooldowns/spread, combat math and health/death/revival orchestration retain their
KB-52/53, KB-48/49/50 owners.


## Equipment ownership (KB-57 / stat-only adjacent KB-59)

See [KB-57 handoff](KB-57-handoff.md) and the
[in-project schema/API](../game/gameplay/equipment/README.md). `loadouts` is bound
once after retained participant IDs/status targets, before the legacy bridge.
It is the sole equipment instance/level/handle owner. Participant/actor weapon
properties and legacy loadout projections are detached reads. The former
DefenderStatSources equipment metadata/ports are removed, not duplicated.

Frozen eligible weapon/gear pools include unpicked roster content. One copy per
ID per participant, independent weapon/gear tracks, explicit complete levels and
maxima, exact effect/stat previews and revision/instance guarded operations are
implemented. Effective StatSet slot counts supply capacity. Capacity loss retains
all items/contributions and reports over-capacity, blocking new acquisitions in
that track until space exists; upgrades/removals remain legal. No implicit
replacement/discard rule exists. KB-65 retains rolling, outstanding-offer and
entitlement ownership; equipment commands currently serve trusted integrations.

Stat gear uses existing StatSet sources, its one evaluator and actual Reach/
Attack Speed consumers. Only the existing starter is scheduled; its equipped
step supplies actual sweep/range/damage/interval. Other weapon instances await
KB-58 scheduling/patterns. Event-triggered gear/attribution remains KB-59/50.
Physical removal retains the loadout; disconnect freezes permanent changes while
StatusRuntime retains original temporary expiry. Shutdown revokes equipment and
statuses before health/stats close, including repeated/reentrant callbacks.
There are no new phases, stat evaluator, HP writer or status owner. Normal entry,
solo pause, multiplayer menus and UI authoring retain their accepted contracts.
