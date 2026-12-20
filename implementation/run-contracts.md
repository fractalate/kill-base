# Run contracts (KB-38)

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
   `RunConfig.errors()` checks the envelope; catalog reference validation is KB-39.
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
metadata only: no HP, cooldowns, live actor references, inventory or RNG state.
The currently shared content facade is read-only by convention; KB-39 replaces
the global selection and validates references. Contracts use deep value copies.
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

`CommandResult` contains `accepted`, a stable `code` and detached value `data`.
Boundary rejection codes are `run_closed`, `not_authority`, `wrong_run`,
`unknown_participant`, `invalid_payload`, `unknown_entity`, `entity_not_owned`,
`unknown_attack`, `attack_source_mismatch` and `unknown_service`. Services add
specific codes such as `unsupported_operation`, `invalid_target` and
`invalid_direction`. Rejection must not change state or emit a success event.
An accepted command means its service committed the operation. It does not
promise a subsequent attack hit or a future building task completed.

[`run_service.gd`](../game/core/session/run_service.gd) provides the implemented
ports `execute(Command) -> CommandResult`, `read_model() -> Dictionary`, and
`shutdown()`. Returned models/results are values, never writable live state.
The current context delegates immediately; KB-40 owns serial command queues,
tick-stamped results, semantic event envelopes and named RNG/clock services.
Those consumers use EventId for idempotence; live-run persistence/event sourcing
and exact cross-platform physics replay are not requirements.
The semantic event envelope to implement in KB-40 is `event_id: EventId`,
`tick: int`, `kind: StringName`, optional typed participant/entity/attack IDs and
a value-only payload. Events report settled facts, never UI instructions.

## State owners and extraction ports

Each row identifies one writer for each mutable datum. Other systems query or
request changes. A service may own several cohesive state objects; extraction
does not require a new class for each row or field.

| State | Current owner | Destination service inputs → outputs | Ticket |
| --- | --- | --- | --- |
| Frozen selections/pools | RunConfig; static Content facade supplies prototype defaults | Catalog resolves definition IDs → immutable definitions/config | KB-39 |
| Membership, IDs, bound service lifetimes | RunContext | Starting lineup, entity/attack registration → scoped IDs, validation | KB-38 |
| Tick, seed/RNG, spawn schedule, serials, diagnostic arrays, defeat | RunController; Schedule owns prepared spawn queue | Clock/dispatcher/WaveDirector/Lifecycle: config, commands, settled casualties → ticks, events, outcome | KB-40, KB-69, KB-71 |
| Device, held keys/sticks/mouse, focus/menu state | LocalInput; controller focus/menu; RunMenu navigation | Input/session adapter: local events/connection → ID/value commands | KB-54, KB-79, KB-84 |
| Defender HP/XP, immunity, swing timer, aim/facing/physics position | Defender node | Participant/Health/Loadout/Stat services: IDs, intent, modifiers → state snapshots and damage/attack requests | KB-45, KB-49, KB-54, KB-58 |
| Runner HP, navigation, entry, contact/melee timers, physics position | Each Runner node | Enemy/TargetQuery: definition, clock, geometry, targets → motion/attack requests | KB-60 |
| Building HP/lifecycle, markers, solids, geometry/routes caches | World.BuildingState; World owns physical/cached representation | Building/MapRoot: IDs, damage/action results → operational state, geometry changes | KB-42, KB-66 |
| BP | Team balance | TeamWallet: serial credit/payment requests → accepted/rejected balance changes | KB-66 |
| Repair target/time/origin/block flag, turret timers | RunController | BuildingAction/Attack service: actor intent, clock, wallet, geometry → work state/payment/attacks | KB-58, KB-66 |
| Drops and pickup serials | Drops | Pickup/XP/Offer: deaths, eligibility, claim order, frozen lineup → exclusive claims, hundredth XP, banked offers | KB-64, KB-65 |
| Stats/status timers, critical sample, damage/death attribution | Prototype direct fields/calculations; new state awaits owning tickets | Stats/Status/Attack/Health: IDs, modifiers, components → effective values, one sample/attack, exactly-once casualty | KB-45–KB-52 |
| Beams/flights/flash/draw caches, sprite images, HUD labels | CombatDisplay, Standing, SpriteCatalog, HUD | Presentation: read models/events → visuals; never a gameplay mutation owner | KB-40, KB-72 |
| P01 setup and P03 pending actions/scenario flags/images | Optional scenario modules under the run | Debug adapter: explicit fixture setup/actions → same production services | KB-80 |
| Local Gems/store/Generation/receipts; connections/host/votes/metrics | Future owning services; not yet implemented | LocalProfile/Session/Ballot/Metrics: results/commands → durable receipts, membership, ballots, counters | KB-71, KB-73, KB-76, KB-78, KB-83 |

## Tick-phase contract

KB-40 implements these authority phases; services must not independently advance
gameplay time from wall-clock callbacks. All gameplay RNG uses named run streams
(waves, combat, drops, offers); presentation randomness is separate.

1. Admit and serially validate commands against current state; serialize claims
   and payments. No particular winner is promised for simultaneous claims.
2. Expire statuses, temporary modifiers and gameplay timers on the run clock.
3. Dispatch scheduled arrivals, move actors, update targets and geometry.
4. Form attacks from the relevant snapshot, sample once per AttackId, then settle
   damage/statuses and attack effects through their owners.
5. Settle deaths/revivals, attribution, rewards, pickup claims, XP and building
   work. Exactly-once death settlement precedes outcome evaluation.
6. Evaluate wipe/clear/continuation after casualties settle. A simultaneous
   final kill and unrecoverable team wipe is a loss. Publish read models/events.

Solo pause stops every gameplay phase/timer. Multiplayer menus do not pause the
authority. Difficulty and the original lineup remain fixed through departures.

## Prototype migration and verification

[`legacy_run_adapter.gd`](../game/core/session/legacy_run_adapter.gd) wraps the
current controller by weak reference. At first Start it captures the configured
P01/P03 seed and current prototype content IDs. `legacy.move` validates a bounded
direction and the participant-owned Defender EntityId, then calls the existing
physics movement. Ordinary controller ticks use this command. Its read model
exposes clock, HP, XP, BP and defeat without retaining a HUD or local device.
The prototype multiplayer flag changes pause rules only; it does not add seats
or promise working network play. Its authored difficulty remains one.

The remaining prototype fields, legacy event arrays/serials, scenario hooks,
sprite-aware entry checks and direct debug mutations stay with their existing
owners during extraction. This ticket does not make the entire old run headless
or able to select two independent maps; KB-39/40 deliver those behaviors.
When extracting a service, move its state and callers together, route mutations
through its port, remove the migrated legacy field/path, and run the focused
fixture plus session compatibility checks. Do not mirror live state in both.

Run `tools/game-test run_contracts session controls` for the boundary and normal
adapter path; `tools/game-test --clean` includes P03 integration and rendering
fixtures. See [KB-38](../tickets/history/KB-38.md) for actual results and remaining
manual verification. No proposed phases or future service rows imply completion.
