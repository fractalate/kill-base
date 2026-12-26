# Working agreement

## “Do the next thing”

Read [the prepared next task](implementation/next-task.md), then check its tickets
with `tools/ticket`. Implement the prepared batch through its combined reviewable
outcome, including necessary integration and verification. Do not stop after only
the first prerequisite ticket in that batch.

The user prefers larger coherent chunks of work. Group related tickets when
their dependencies can be satisfied within the batch and they produce one
playtestable outcome. Preserve actual blockers and acceptance criteria. Use
engineering judgment for routine choices, and continue unaffected work when a
material product decision needs clarification. Avoid adding unrelated work just
to increase batch size.

For each delivered batch, explain its purpose in one plain-language sentence
and give a very brief manual test (roughly three steps) with visible expected
results. Explain developer-only checks as such; avoid assuming knowledge of
internal systems.

After the user accepts a batch, record the acceptance, close only the accepted
records, and refresh the prepared next task for the next coherent chunk. A request
to prepare the next prompt does not itself request implementation of that batch.

## Project skills

Use [game-design-implement](.agents/skills/game-design-implement/SKILL.md) for
implementation and playtest fixes,
[game-design-ticket](.agents/skills/game-design-ticket/SKILL.md) for ticket state,
and [game-design-plan](.agents/skills/game-design-plan/SKILL.md) when preparing work.
The ticket and epic records remain the detailed plan and acceptance criteria.
Keep `design/` read-only outside the explicit brainstorming workflow.

Preserve the user-editable scene, Theme, focus and semantic-flow boundaries, and
test real entry/input/GUI journeys when changing player-facing interactions.
Record automated, simulated-input and human results accurately. Leave completed
implementation awaiting user validation until the user accepts it.
