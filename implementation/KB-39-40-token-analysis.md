# KB-39 / KB-40 implementation activity and token review

The implementation took approximately 21 minutes (23:08:03–23:29:12 UTC on 2026-12-20). [Actual local token counters](KB-39-40-token-usage.json) record 6,328,765 input tokens, including 6,150,874 cached input tokens (97.2%); uncached input was 177,891. Output was 55,701 tokens, including 19,955 reported reasoning tokens. Reasoning is included in output, not an additional total. These are token volumes, not dollar costs. The cutoff excludes the subsequent user-requested postmortem. Phase-level token attribution was not measured.

## Necessary scope

These were two cross-system migrations: replacing static selection across content consumers and separating gameplay time/events from presentation. Compatibility included authored Resources, physics, spawning, combat, repairs, restart, debug scenarios and visuals. New configuration-isolation and deterministic replay checks were necessary. Updating obsolete ordinary-hit-immunity expectations followed an explicit current design rule.

## Avoidable overhead

- Broad repository/design reads and irrelevant tool metadata enlarged context. Several batches were truncated and then followed by overlapping reads. Every later model call processed that larger context again, mostly as cached input. The previous KB-38 analysis had already recommended bounded discovery; that recommendation was not consistently applied.
- Large scripted text transformations migrated many consumers before a compiler check. This caused avoidable GDScript inference/static-call fixes and compatibility repairs. Smaller migrations with an early import check would make failures easier to localize.
- The environment again lacked the engine and required libraries. Godot/fontconfig were provisioned during implementation, with graphics dependencies added later. A persistent development image or repeatable preflight/bootstrap would avoid rediscovering this setup.
- Final review happened in several rounds. Later fixes to reentrant command handling, attached-view teardown and preview-versus-final configuration required renewed verification. Each rerun was justified after a code change, but a single earlier lifecycle/ownership review would reduce these rounds.
- Verification was not the dominant wall-clock cost: the three clean full suites reported 14.2, 14.9 and 14.9 seconds. There were 15 game-test invocations including focused checks and failures; graphical checks also ran separately.

## Suggested changes

1. Tickets: add compact implementation handoffs with exact entry symbols, concrete invariants, accepted source headings, scope exclusions, permitted compatibility seams and focused commands. Specify whether fixtures or shipped content are required. Divide future KB-40-sized work into independently verifiable service and integration slices when useful.
2. Skills: require bounded aggregate read output, relevant tool discovery only, environment preflight before edits, and a review of ownership/lifecycle/reentrancy before the final clean suite. Keep skills declarative; store run history here. Keep freshness/hash checks, focused regressions and genuine rendering checks.
3. Architecture: pass resolved content and narrow typed dependencies explicitly at run composition. Gradually remove component-created default content views. Move remaining domain state into its owning service instead of extending a service's weak reference to the entire controller. Put reusable two-world, seeded replay, pause and teardown fixtures in KB-41; retain graphical tests for presentation behavior.

The highest-confidence immediate improvements are bounded reads, environment provisioning and precise ticket handoffs. Expected savings have not been measured; no fixed percentage reduction is claimed. The user accepted KB-39 and KB-40, and both were closed on 2026-12-20.
