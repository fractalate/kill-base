# Prepared next task: durable local profiles and receipts

KB-66 + KB-67 are **user-accepted and Done** as of 2026-12-26, including visible
upgrade charging. The current interface is accepted for now; later refinement is
recorded on [KB-74](../tickets/history/KB-74.md). KB-32 stays open for KB-68.

Implement the complete **[KB-76](../tickets/history/KB-76.md)** outcome under
[KB-35](../tickets/history/KB-35.md). It is ready, with no active prerequisite or
policy blocker. This is the next coherent chunk: versioned profile storage,
atomic transactions, durable receipt deduplication, recovery and a reviewable
isolated demonstration together. This document prepares work; it does not start
implementation.

## Continuation prompt

> Do the next thing: implement KB-76's complete durable local profile and reward
> receipt outcome. Persist Gems, purchase history, Generation, local preferences
> and the last successful server endpoint. Commit receipt deduplication and
> balance changes atomically, with identities safe across process restarts,
> version/migration handling and recoverable backups. Deliver failure-injection
> and restart verification plus an isolated, editable side DEBUG demonstration.
> Preserve the accepted gameplay and menu ownership. Carry the complete ticket
> through verification and leave it awaiting my validation.

## Starting points and reviewable outcome

The ticket and parent retain the detailed acceptance criteria. Current
`game/core/session/ids.gd` values are scoped to one run; they are not durable
receipt identities. `values.gd` checks detached values but is not a disk schema
or persistence layer. No production profile/storage service currently exists.
Introduce the storage owner with injectable temporary paths; inspect the actual
entry/configuration and future KB-77/78 callers before choosing interfaces.

Deliver the profile fields, transactional storage and receipt identity/dedupe
boundary together. Define and document schema validation, version migration,
primary/backup recovery precedence and interrupted write/replace behavior.
Persist dedupe and balance in the same commit. Retrying an award after restart
must credit it once; separate local participants' receipts must credit the same
device profile independently. Reject invalid or unsupported saves explicitly;
keep actor, wave, pending action and other live-run state out of the profile.
Profile data must not silently affect multiplayer stats.

Make the result reviewable through the existing side DEBUG flow, using a clearly
labelled isolated demonstration profile. Synthetic awards and recovery probes
must not change actual device progression. Keep layout, shared Theme, focus and
semantic actions within their accepted editable owners. Use controlled receipt
values to demonstrate storage, not invented scoring, prices or Gem conversion.
Remembering an endpoint is a storage contract; actual connection success remains
with the networking owner.

## Verification and boundaries

Add meaningful temporary-storage tests for round-trip/relaunch, migration,
corruption/backup recovery, interrupted writes/replaces, repeated receipt
processing, multiple local participants and invalid/future schema data. Verify
committed awards and dedupe survive a real process restart. Exercise the real
DEBUG entry/input/GUI journey separately from storage fixtures. Discover new
checks through `tools/game-test --list`; finish with `tools/game-test --clean`
and relevant graphical checks, recording simulated input and human results
accurately. No persistence fixture exists yet.

KB-77/78 retain scoring, completion, Store and tuning prerequisites; their full
outcomes cannot be bundled merely by delivering KB-76. KB-68 remains blocked by
KB-52, KB-64 and activity/reward/Core-dependency policy. KB-79's broader menu
integration remains its own work. Interface refinement is deferred to KB-74;
this chunk should not become a general UI redesign. Do not close KB-35 or other
records from a KB-76-only acceptance.
