# Run-owned statuses (KB-51)

`definition.gd` is the authoring Resource. Put each definition beside its owning
weapon/enemy/building/pickup pack when that content is implemented. Current
examples are **controlled fixtures**, colocated in `debug/status/` and
`debug/stats/`. No named status or shipped buff tuning is selected by this work.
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
KB-52 owns application chance, cooldown and spread rules. The runtime validates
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
| `modifiers`, `blocked_capabilities` | Partial/empty lists intentionally allowed individually; at least one must have content. Stats validates stat names, operations and finite magnitudes. Capabilities are move, attack, contact and building_ability. |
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
