# Run-owned statuses (KB-51 / KB-52)

`definition.gd` is the authoring Resource. Put each definition beside its owning
weapon/enemy/building/pickup pack when that content is implemented. Current
examples are **controlled fixtures**, colocated in `debug/status/` and
`debug/stats/`. Burning/Chill examples and their application rules live in
`debug/elements/`; these are controlled demonstration values, not shipped balance.
`tests/support/status_fixture.gd` builds definitions only; it owns no timer.

`runtime.gd` is a RunService bound as `statuses`. The controller registers
Defender targets with ParticipantIds and the retained StatSet; enemy and building
targets use EntityIds. Registration checks the run registry, rejects duplicate
identities/StatSets and returns an opaque target handle. Runtime records hold
weak StatSet/context references and never retain physical actors.

A trusted producer calls `create_source(kind, label)`, then
`apply(source, target, definition)`. Source kinds are pickup, building, attack
and fixture; targets are defender, enemy and building. Source handles identify
one producer lifetime and may apply to several targets. Each call is one
contribution, so two copies collected by a magnet require two calls. This API is
an internal owner port; it is not a network command or an application roll.
Ordinary producers use the explicit application rules below. The runtime validates
eligibility before creating any modifier or status state.

Required configuration:

| Field | Contract |
| --- | --- |
| `id`, `target_kinds`, `source_kinds` | Explicit identity and eligible target/producer roles. |
| `stack_group` | Required for general statuses; same group means compatible policy/schema. Leave empty for `defender_stat_bonus`, whose key is derived by stat and target. |
| `stack_policy` | `independent`, `duration` or `strength_duration`. No inferred default. |
| `duration_ticks` | Positive 60 Hz authority duration. |
| `max_stacks` | Explicit 1–1,000,000, or explicit `-1` for unlimited count. |
| `max_duration_ticks` | Explicit positive remaining-duration horizon, at least one application duration, at most 2,147,483,647 ticks. This is not a wall-clock timer. |
| `overflow_policy` | Explicit `reject`. No silent clamp, refresh or replacement. |
| `differing_strength_policy` | `add` for additive modes; explicit `reject` for duration-only. Strongest-wins remains unimplemented. |
| `source_retirement` | Explicit `retain` or `revoke_group`. The latter revokes every affected group, including other contributors. |
| `revocation_policy` | Explicit `contribution` for independent timers; explicit `group` for shared timers. |
| `modifiers`, `blocked_capabilities` | Partial/empty lists intentionally allowed individually; at least one must have content unless `behavior` is `burning`. Stats validates stat names, operations and finite magnitudes. Capabilities are move, attack, contact and building_ability. |
| `defender_stat_bonus` | Defaults false for a general status. True requires one additive modifier, Defender-only eligibility, both pickup and building sources, strength_duration and no action restrictions. |

Independent mode contributes a separate temporary StatSet source per application;
each expires at application tick + duration. Duration-only keeps one unchanged
strength and adds duration to time remaining. Strength-and-duration sums additive
strength and adds duration, with the full combined modifiers lasting to final
expiry. Multiplicative modifier operations are rejected for this additive mode.
Flat and percentage bonuses to a Defender stat can share a timer: both stages
remain distinct inputs to the **existing StatSet evaluator**. Combined same-op
magnitudes must stay within StatSet's +/-10^12 input envelope; failure rejects
before mutation. Gameplay strength caps beyond these numeric bounds are not
selected for unresolved named effects.

Within a group, conflicting limits, modes, source-retirement/revocation policies
or capability sets reject rather than letting acquisition order pick a policy.
General combined statuses also require matching modifier stat/operation schemas;
duration-only requires identical modifiers. Pickup/building bonuses derive one
key from the stat and Defender, irrespective of definition/producer IDs. Both
producers must author compatible limits/policies. Different stats and Defenders
have separate groups. Accepted definitions and published read models are detached.

`handle.remove()` explicitly revokes its configured contribution/group.
`retire_source(source)` ends producer admission and applies its explicit policy.
`retire_target(target)` revokes all target contributions and gates. Removing a
Defender actor does **neither**: Participant and temporary Luck retain their
original expiry. Disconnect freezes permanent StatSet sources without freezing
status expiry; team Luck calculation remains KB-63. Enemy physical removal
retires its target; building destruction/reconstruction preserves its site target
and the existing standing/ability checks. Site retirement belongs to its owner.
Run shutdown closes admission and revokes all statuses before health/stats close;
repeated shutdown/removal is inert. Handles keep weak runtime references and
check object/domain ownership, so old or foreign handles cannot address a new
participant/run. Target/source retirement requested during a stat callback is
queued until that mutation commits; synchronous shutdown closes immediately.

Expiry uses only the run's `expiry` phase. Movement commands commit **before**
expiry; enemy movement, Recovery, automatic attacks, hits/contact and building
work use the later state. Restrictions don't consume attack/contact deadlines.
`allows(target, capability)` denies unknown/retired handles or capability names.
Forced crowd/rebuild displacement retains its existing owner; a move restriction
prevents voluntary movement, not physical displacement.

`read_model()` exposes only scoped IDs, target roles/capabilities, frozen
configuration, original producer labels/roles, contribution modifiers, aggregate
shared modifiers and remaining/expiry ticks. A UI may display these values;
reading/rendering never advances a timer. `legacy` includes this model for views.

See [the handoff](../../../implementation/KB-51-handoff.md) for actual checks,
authored-value tracing, DEBUG reproduction and remaining ownership.


## Explicit applications and frozen content

`application_rule.gd` is an Inspector-editable Resource with three required fields:
`effect` (a valid StatusDefinition), `chance` (finite ratio 0–1), and
`cooldown_ticks` (nonnegative 60 Hz authority interval; zero intentionally permits
another attempt on the next producer invocation). Its negative defaults reject.
A pack may place these Resources in weapon-step `weapon.effects`, enemy
`contact_effects` / `melee_effects`, or building `gun.effects` (including upgrade-path guns). Catalog compiles
only these application Resources into detached value snapshots before validating
and resolving the run. No Resource or live instance enters RunConfig.
Empty/absent effect lists intentionally mean no effects: fire damage alone never
creates Burning. Invalid supplied lists reject preflight with field diagnostics.
A producer cannot list the same effect ID twice; independently owned producers
may apply it separately.

`Runtime.attempt(source, target, rule, optional_sample)` checks definition,
source/target eligibility, available stats/health, stacking limits and frozen-Chill
immunity before inspecting cooldown or drawing from the existing `combat` stream.
One admitted attempt consumes its application cooldown even when its chance misses.
Invalid, ineligible, paused, frozen-Chill and cooldown attempts consume no RNG and
create no effect/cooldown entry. The cooldown key is **source instance + target +
effect ID**. Another source/target/effect remains independent. Explicit samples
are internal deterministic tooling; no ordinary player action supplies them.
The low-level `apply` port remains for trusted, already-decided applications.

Production weapon/building hits pass their explicit rules after damage settlement
against surviving recipients. Their effect cooldown is distinct from attack timing.
Enemy contact attempts run while eligible contact persists, including between
direct damage hits. A producer instance owns one source lifetime; weapon removal,
actor removal and run shutdown release admission without erasing retained burns.
Building guns and building contact are distinct producer instances. Enemy melee
and contact share their enemy instance's effect cooldown.

A building may additionally author `contact_attack`, with exactly `damage`,
`critical_chance`, positive integer `interval_ticks`, explicit `target_kinds`
(nonempty subset of `enemy`, `defender`) and `effects`. The production contact
caller checks the building's HP, attack/ability/contact permissions and actual
recipient ground hitbox. Effect attempts use their own cooldown; damage has a
separate per-building/per-target deadline. These contacts do not implement fire
spread: a directly ignited building never becomes a spread emitter.

## Burning

Choose `behavior = "burning"`, independent stacking and explicit existing stack,
retirement and revocation policies. Required numeric fields are `periodic_damage`
(positive finite fire damage, at most 1,000,000), `periodic_interval_ticks`
(positive, dividing `duration_ticks` exactly), `spread_chance` (finite 0–1) and
`spread_interval_ticks` (positive). No dummy modifier is necessary.
All other behaviors require the periodic/spread fields to retain their inert
values: 0, 0, -1, 0. `behavior` intentionally defaults to `generic` for existing
stat/restriction definitions; unknown behavior rejects.

The controller binds the existing Combat service and each status target's actual
health entity. Attributed sources supply a scoped entity, optional participant
and valid Power/Mind/Luck snapshot to `create_source`. Production producers update
this snapshot when applying a new contribution. Each burn explicitly captures the producer-supplied
source-stat snapshot **at application** and forms one noncritical fire packet
through Combat. Weapon hits supply their already-formed attack's source stats;
contact producers supply their stats when attempting application. This is the Burning policy; other named effects' snapshot rules remain
with their owners. Every pulse uses current target defenses through the existing
damage calculator and normal health/casualty/reward transactions. Periodic damage
makes no critical or application roll. Removing the producer preserves the formed
packet's original attribution. Targets/participants/runs never share mutable entries.

Pulses occur after each complete interval, including the final duration endpoint.
The `expiry` phase queues due contributions before removing expired entries.
The ordinary hit phase prepares all due and direct hits before settling them;
a final pulse retains its packet until that settlement finishes. Expired fire
cannot spread in that same tick. Explicit revocation before hit formation cancels
queued pulses; source retirement follows the definition's explicit retain/revoke
policy. Shutdown cancels pending work and releases all packets. Rendering and
queries never advance timers. Solo pause stops the authority clock.

Physical spread checks both actual ground hitboxes (the existing 0.2-pixel contact
margin), source/recipient roles and the source's contact permission before any
roll. Only burning enemies emit; buildings never receive spread. Defenders can
receive it only when the frozen run modifier allows it. These spread roles are
independent of the original ignition's target/source eligibility: an enemy-only
building ignition can subsequently spread to a Defender when the option allows it. The oldest active burn
on an emitter supplies the explicit spread definition; each emitter/recipient/
effect retries at its authored interval, independently of the original ignition
chance. New spread attributes damage to the emitting enemy, with team attribution.
It does not inherit a player's original ignition credit. The demo's ordinary burn
uses a provisional 2% spread chance; the separate contact demonstration explicitly
uses guaranteed spread to make geometry and the option observable.

## Chill and captured Freeze

Choose `behavior = "chill"`, independent stacking, one negative `move_speed`
`percent` modifier and explicit `freeze_capabilities` containing at least `move`,
`attack`, `contact`. Additional supported restrictions are authored explicitly;
the demo also blocks building abilities. An actor must have the relevant StatSet
stat. Buildings already support Burning and restrictions through the same runtime;
Move Speed changes on buildings without that stat reject with `missing_stats`.
Dynamic building stats remain with their existing owner.

All active Chill contributions on one target count toward the 100% threshold,
including independently attributed sources. The transformation creates one Freeze
with the **longest remaining Chill lifetime measured at that instant**. Existing
Chill entries retain their identities and original expiry; removing/expiring one
cannot shorten the captured Freeze. New Chill is rejected before RNG/cooldown
while frozen. At thaw, all naturally contributing Chill deadlines have elapsed,
so an ignored late application leaves no slow behind. Movement, automatic attacks,
enemy contact and building attacks query the existing capability permissions.
No second movement evaluator or timer is introduced.

## Editable demonstration and value trace

Side DEBUG offers **Fire and ice / Defender spread OFF** and **ON**. Each creates
its own Start-frozen configuration. Pause → **Next case** resumes and cycles:
fire pit, staggered Chill, touching/separated recipients. Its authored probe scene
owns placement markers and its exported settings Resource; the driver only schedules
producer applications on authority phases. Runtime owns effect timing and Combat
owns every HP change. The original generic status demonstration remains available.

Edit `debug/elements/burning.tres::periodic_damage` (currently 5), then start a
fresh demonstration. Its owning `ignition.tres` selects guaranteed application
and a 120-tick cooldown. The complete trace is:

`burning.tres → ignition.tres → fire_pit.tres::contact_attack.effects → Catalog
value capture/validation → resolved RunConfig → Content building placement →
production contact producer → Runtime independent entry/formed packet → Combat
calculator → World/HealthState HP → casualty service and visible status indicator`.

`debug/elements/chill.tres` authors -25% and 600 ticks. The demonstration settings
Resource authors applications at 0/60/120/180/720 ticks; the real runtime freezes
at 180, ignores the late attempt at 720 and thaws at 780. No demo computes damage,
movement reductions or a separate thaw timer. `presentation/effects/status_display.tscn`
owns the indicator colors/radius and draws only runtime values.

Solo Configure's **Advanced Options → Enemy Fire Spread to Defenders** uses the
same retained draft transaction as seed: Apply commits, Cancel/Back discards,
and only Start freezes it into the run. It is not a device preference. The screen,
shared Theme, focus Resource and semantic action remain separately editable.
Multiplayer host/lobby controls remain with KB-86; these fixtures imply no networking.

Developer verification entries are `tools/game-test named_effects` (including its
UI journey), plus the existing `status_runtime`, `combat_pipeline`, `solo_entry`
and `ui_contract` regressions. Graphical input is simulated; human playtesting and
physical devices require separate user validation. Optional DEBUG removal does
not remove production effect behavior or the ordinary Configure option.


## Replacement boundaries

Burn damage and contact propagation are separate operations. Packet creation,
`form_periodic_hits`/`finish_periodic` and expiry keep existing burns running
independently of the controller's `_spread_fire` call into `spread_contact`.
Changing/removing that contact caller does not cancel burns already admitted.

Current implementation limits are explicit: both operations still live in
`runtime.gd`, and `definition.gd` requires spread configuration alongside Burning's
periodic fields. They are not standalone plug-in modules. Replacing a policy may
need local wiring and an authored-definition migration. The user accepted KB-52
with an expectation of independently replaceable burn and spread behavior; future
named-effect work must preserve that boundary and extract concrete policy
components when extending these callers, rather than entangling either policy
with shared lifetimes, Combat or presentation. Acceptance does not endorse the
current burn/spread tuning as final balance.
