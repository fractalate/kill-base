---
id: "KB-9"
title: "Rebuild a breach and safely restore collisions"
type: "ticket"
status: "open"
conclusion: null
epic: "KB-2"
depends_on: ["KB-8"]
blockers: []
design_sha256:
  design/specification/README.md: "b5b652560856548418b589965282b149b0511d9c46ef32ad2a6a147a8ab011d4"
  design/rules.md: "f73e8a7cdd37e82ec57694d4754b80090012e999719293141446212226842892"
  design/scenarios.md: "f36cc6038b678c601ffb3f066fcca2addacc302f2b651a608a0bee73f3646197"
  design/specification/playtesting.md: "b68908b28a8ce54e8d4358ab5a49b8ed88af2d9a9b56c043e5b59edcd2463383"
---

## Overview

Let both sides exploit a broken wall until the final repair increment. See Caught in the breach and Rebuilding a destroyed turret.

- `design/specification/README.md` — Simulation and content
- `design/rules.md` — An ordinary wave
- `design/scenarios.md` — A breach in the wall
- `design/specification/playtesting.md` — P01 | Can I save the crossing?

## Work

Mark a barrier for an early breach. Reuse repair increments on rubble. Show yellow progress, retain partial HP on release and let enemies damage rebuilding structures. Keep rubble passable and turrets silent until full HP. At completion displace occupants safely, restore collision and operation, and refresh routes. Respect normal contact timing after displacement. Recheck routes for each footprint and keep displaced Defenders inside map bounds.

## Acceptance

One increment short of full, both sides can cross. Completion restores the wall without crush damage. Rebuilt turrets resume firing only at full HP. Core loss prevents completion.

## How to test

Let the marked barrier fall. Cross it and watch a runner cross. Test rebuilding with the shoulder button and separately with E. Rebuild from the edge, pause one tick short of completion and repeat. Finish and check both must detour. Use repeatable cases with Nao and a runner in the footprint, a damaged rebuilding turret and Core loss before the last increment.
