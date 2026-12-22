# KB-25 work and token-efficiency notes

2026-12-22. Exact input/output/cached/reasoning token counters and billing are
not exposed by this session's tools. This is a qualitative work ledger, not an
invented token count or percentage allocation. No sub-agents were used.

| Work area | Result / reason for cost |
| --- | --- |
| Requirements and current callers | Reviewed the requested contracts/tickets, relevant design headings, actual actor/rule/catalog/clock/view callers and KB-41 fixtures. This is necessary context for preserving accepted behavior. |
| Implementation | One stat evaluator, owned contribution ports and one per-actor health writer, integrated into real gameplay. Controlled fixtures fill explicitly missing owners. |
| Verification | Measured travel/cadence/Recovery/collection, source/solo/run isolation and lifetime checks, graphical regressions, clean import/launch/full suite and no-playtests coverage. Exact results live in the KB-25 ticket. |
| Handoffs and tickets | One shared contract plus short owner-specific notes and removal of fulfilled prerequisite gates. Broader acceptance and formula blockers remain visible. |
| Rework/environment | Oversized early read batches caused truncation/rereads. Development corrected a 59-versus-60-tick expectation, GDScript heterogeneous-loop type inference, Godot missing-meta diagnostics and a closed-health maximum snapshot. Initial graphics attempts required missing X11 libraries/display selection before passing. |

The largest likely token contributors were reading/reasoning across several
contracts and callers, implementing and reviewing the integration/fixtures,
and documenting ownership. Oversized tool output and repeated long inline
commands were avoidable context overhead. Environment/test iteration added
work, although test logs were mostly kept on disk and returned as summaries.
The delivered live checks and explicit seams should reduce rediscovery in the
next status, participant, equipment, health and UI slices. Lines changed and
passing test counts are evidence of output/coverage, not measures of token ROI.

For the next slice:

1. Start from `KB-25-handoff.md` plus narrow `rg` symbol/caller searches. Bound
   each batch's combined output; inspect exact log sections only after failures.
2. Run one engine/font/display smoke probe before a graphics matrix. The
   environment guide now includes the X11 libraries required here.
3. Keep fixture time in explicit ticks and annotate types at heterogeneous
   GDScript loops. Review shutdown/observer/phase boundaries before final suites.
4. Keep shared policies in the handoff and link short ticket deltas. Maintain
   concrete acceptance evidence and remaining owners without repeating contracts.
5. For quantitative tracking, export the session's real usage counters, including
   input, cached input, output/reasoning as the interface reports them, and wall
   time. Record totals at discovery, implementation, verification and handoff
   boundaries; compare similar accepted slices. This session cannot recover those
   billing counters, so it does not claim which phase consumed an exact share.


## Architecture revision

The skill update adds a concise authoring/ownership contract to ticket work and
implementation-quality criteria to implementation work. The stats revision makes
pack profiles complete, removes calculator defaults and duplicate metadata,
names source operations explicitly and replaces positional definitions with named
fields. Its authoring fixture changes a real catalog profile and compares actual
travel, cadence, Recovery and collection, alongside resource/field diagnostics.
Verification remains evidence for correctness; the source/data trace and removal
of hidden ownership were reviewed separately. Usage counters remain unavailable.


The revision used named fields and direct source operations without adding a new
framework or parallel services. One new authoring fixture initially needed an
explicit nested-Dictionary type annotation and direct error-array comparison
instead of inspecting serialized error text; both were corrected before final
checks. YAML support was installed for the existing skill validator. Focused
checks stayed scoped, and detailed engine output remained in ignored build logs.
