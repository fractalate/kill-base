# KB-38 token and activity analysis

Measured current session `01a295a7-0b23-7632-9fd7-765808598071` through 2026-12-20T23:02:58.873Z. Source: actual local session `token_usage_record` counters; [per-call data](KB-38-token-usage.json) contains no prompt text, tool output, credentials or reasoning content. Final-response and later verification tokens are outside this cutoff.

## Measured use

33 model calls consumed **2,584,696 input tokens**, of which **2,484,350 (96.1%) were cached**. Uncached input was **100,346**; output was **27,718**, including 6,821 reported reasoning tokens. Reasoning is a subset of output, not another charge to add. These are token volumes, not dollar costs: billing/rate information was not available.

| Broad activity | Activity | Calls | Input | Cached input | Uncached input | Output |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Understand | Workflow, design reconciliation and code reconnaissance | 7 | 263,283 | 211,254 | 52,029 | 2,748 |
| Implement | Run contracts and prototype adapter | 5 | 371,966 | 357,709 | 14,257 | 8,730 |
| Integrate and verify | Contract fixture, ownership documentation, test environment and compatibility checks | 10 | 850,698 | 838,315 | 12,383 | 6,101 |
| Review | Review ownership coverage, record verification and analyze token usage | 8 | 776,982 | 763,610 | 13,372 | 5,723 |
| Analyze | Generate and review token/activity report | 3 | 321,767 | 313,462 | 8,305 | 4,416 |

Phase boundaries use activity markers, aligned to the model call that emitted each marker. The final analysis phase starts with report generation. Documentation, tests and review overlapped; this is useful coarse attribution, not exact function-level accounting. The JSON preserves individual samples. Input counts repeatedly include existing context; they do not represent that many unique source tokens. Hidden reasoning is not inspected or attributed beyond its reported counter.

## Where the volume went

- **Context carried across calls.** The high cache share demonstrates that most input volume was reused context. The system/developer/tool catalog is already substantial before repository work. Keeping later calls narrow reduces new input, but every additional model round trip still processes a growing context. Aggregate cached tokens are not equivalent in cost to fresh input.
- **Oversized discovery output.** My initial broad tool search printed full descriptions for unrelated matches; its raw result reported 31,799 tokens before truncation. The text actually returned was capped. Three early responses were approximately 40,000 characters each. Across the sampled run, tool response text totaled 265,674 characters (a size proxy, not tokenizer counts). Full design/source batches also exceeded the combined response budget. This was avoidable execution overhead, not a requirement of the implementation skill.
- **Repeated contract discovery.** The parent epic mixes scope, ownership, portfolio and decisions; KB-38 lists five design files and the parent adds setting/wave sources. Topic files contain accepted rules, ideas and long potential playtests together. Whole-file reads and overlapping section reads brought some of the same material in repeatedly. The large design-tree migration doubled scan listings into “since last scan” and “pending review.” Partial review was correctly left pending.
- **Implementation and documentation.** New contracts needed typed IDs, configuration/value isolation, authority validation and lifecycle behavior. The ownership map required distinguishing existing state from future services. That output is useful reusable context, but the full map should be read selectively on later tickets.
- **Environment and verification.** The environment had neither Godot nor fontconfig. Installing them took extra calls, followed by focused checks and a clean full suite. A legitimate teardown concern found in final review caused a small fix and one more clean suite. The final suite passed 13/13; duplicate clean verification was justified by that change.
- **Measurement overhead.** Session-log discovery, phase markers and this analysis added calls and output. Totals include that overhead. No subagents were used, and no general profiling framework or skill rewrite was added.

## Process and skill refinements to consider

1. **Bound discovery output by the whole batch.** Discover tool names and one-line summaries first. For repository searches use names/headings and a small line budget, then read exact sections. Do not print full ALL_TOOLS metadata. In batched calls, the sum of per-command budgets must fit the outer response budget.
2. **Give implementation tickets a compact handoff.** Add precise entry files/symbols, the relevant accepted design excerpts or stable heading anchors, invariants and scope exclusions, and one focused verification command. Keep the parent ownership map as a reference. Use existing hash/freshness checks to decide what needs rereading; this run did not demonstrate that those checks themselves should be removed.
3. **Summarize design scan counts, then list relevant changes.** Keep changed-since-observation and pending-review distinct, but expose bounded/path-filtered output. A reviewed baseline or source-section ledger could avoid repeated full-tree reports; any ledger needs digests and must not imply unperformed review.
4. **Provision the verification environment once.** Document/bootstrap the Godot version and system libraries in the development image. Keep tools/game-test’s current terse success output. Run focused checks first and one clean suite after final code review; repeat only after changes or unresolved failures.
5. **Use coarse, cheap telemetry.** Record broad activity/activity boundaries and per-call cached/uncached/output counters; inspect large outputs after the run. Do not repeatedly dump telemetry into the conversation. A short report plus raw counters is sufficient for comparisons.

## Architecture implications

- Keep state with its owning service and pass IDs/value commands across the seam. This makes a change understandable from its service, contract and focused fixture, without reopening controller/UI/map internals together. KB-38 establishes the boundary and single-context service ownership; later tickets must finish extracting the remaining direct mutations.
- KB-39 should eliminate static selected-map/Defender state. KB-40 should remove gameplay dependence on sprites/HUD and extract the clock/dispatcher. KB-80 owns debug-flow migration. These are already ticketed; folding them into KB-38 would raise this run’s cognitive scope and duplicate their acceptance work.
- Prefer direct, explicit dependency constructors and small service fixtures. Avoid a generic framework, duplicated production rules in fixtures or a second mutable copy of legacy state. Read models and immutable content help callers stay local.
- The new [contract map](run-contracts.md) is the navigation aid for subsequent tickets. Update the owning rows as fields move; do not accumulate a narrative of previous attempts in skill definitions.

This is one architecture-foundation run, not a representative average. It supports reducing repeated discovery and environment setup, but does not measure a causal saving from a particular architectural split. Compare a follow-up extraction using the same counters and acceptance quality before changing the skills broadly.
