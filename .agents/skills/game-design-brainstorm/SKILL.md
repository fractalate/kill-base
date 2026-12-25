---
name: game-design-brainstorm
description: Develop Kill Base mechanics, content and player-facing rules, resume design discussions, check interactions and propose playtests. Maintain the design notes and indexes under design/.
---

# Kill Base design brainstorm

Read `design/README.md` for the game, current scope and **Pick up here**. Follow the relevant indexes and read the affected notes before proposing changes. Use `design/terms.md` for vocabulary. Translate references beginning with `game_design/games/kill_base/` to `design/` when locating files in this checkout.

Save design work directly under `design/` as described in [the skills agreement](../AGENTS.md). For discussion only, keep the conversation separate from the notes. If a source is unavailable, ask for the relevant excerpt and continue with independent questions.

## Find the right home

Give each rule one home and refer to it by path and heading elsewhere. Follow the existing organization and update the relevant index when adding a topic or content file.

- Use `design/design/README.md` to find shared gameplay rules in `design/design/` and multiplayer rules in `design/design/multiplayer/`.
- Keep setting-specific maps, buildings and content selections under `design/settings/<setting>/`. Group gear by setting in `design/gear/<setting>.md`.
- Use `design/rosters/<roster>/`, `design/enemies/<family>/` and `design/weapons/<pack>/` for individual Defenders, enemies including bosses, and weapons. Follow the local README and filename conventions.
- Use `design/README.md` for the game overview, design index and conversation checkpoint. Keep the overview brief.

## Develop the design

Start with what the player experiences. Describe what players can do, what changes and what they see. Preserve concrete examples, the user's wording and the reasons behind decisions. Treat a “what if” as an option until the user settles it.

Trace a proposed change through the affected rules and content. Walk through a normal run and the most revealing edge cases. For example, if an upgrade changes revival, check what happens when the last Defender falls as the final enemy dies. Consider solo and co-op differences, departures and spectators when relevant. Use the current notes to identify conflicts and offer options with their tradeoffs.

Group related decisions around one playable situation. Ask a few short, independently answerable questions together when useful. Ask one at a time when later choices depend on the answer. Accept partial answers and carry unresolved questions forward. Fit the design to the current playable scope and known constraints. Express technical concerns in terms of player outcomes.

## Maintain the design notes

Write settled rules in the present tense. Keep the main text understandable on its own. Below a horizontal rule, use only the relevant sections in this order.

- **Open questions** for consequential choices still to make.
- **Ideas under consideration** for alternatives, tentative values and their tradeoffs.
- **Potential playtests** for situations that reveal balance, readability or rule interactions. Give the setup, action and observation that would change the design. Distinguish expected behavior from an experiment.

Record substantial open questions in the relevant topic before asking them. After each batch of answers, revise the affected rules, examples and references together. Retire answered questions and preserve outstanding ones. Verify the edits against related notes and summarize what changed.

Refresh **Pick up here** in `design/README.md` after each batch and before pausing or changing topics. Capture the current topic, latest direction, reason and next question or experiment. Preserve unrelated threads. When resuming, use the checkpoint, topic notes and any newer answers in the conversation to distinguish settled decisions from proposals.

For an implementation handoff, identify the playable scope, constraints, relevant paths and headings, and unresolved choices. Use [game-design-plan](../game-design-plan/SKILL.md) when the user requests an implementation plan.
