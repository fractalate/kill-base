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
  design/specification/README.md: "fe03826fbcfcc490d83f62d53157aa78ef303d7dcf320ccc19db3110090edb3a"
  design/rules.md: "b23c921d218d55769a2d466ce300dcfb6e3884455fde7b4b65619248077d05fd"
  design/scenarios.md: "f36cc6038b678c601ffb3f066fcca2addacc302f2b651a608a0bee73f3646197"
  design/specification/playtesting.md: "797da935cd284e5114068519dd09fa1bcb55100188d8f19d6d7d9aa6ed16a8c0"
---

## Overview

Let both sides exploit a broken wall until the final repair increment. See Caught in the breach and Rebuilding a destroyed turret.

- `design/specification/README.md` — Simulation and content
- `design/rules.md` — An ordinary wave
- `design/scenarios.md` — A breach in the wall
- `design/specification/playtesting.md` — P01 | Can I save the crossing?

## Work

Mark a barrier for an early breach. Reuse repair increments on rubble. Show yellow progress, retain partial HP on release and let enemies damage rebuilding structures. Keep rubble passable and turrets silent until full HP. At completion displace occupants safely, restore collision and operation, and refresh routes. Respect normal contact timing after displacement.

## Acceptance

One increment short of full, both sides can cross. Completion restores the wall without crush damage. Rebuilt turrets resume firing only at full HP. Core loss prevents completion.

## How to test

Let the marked barrier fall. Cross it and watch a runner cross. Test rebuilding with the shoulder button and separately with E. Rebuild from the edge, pause one tick short of completion and repeat. Finish and check both must detour. Use repeatable cases with Nao and a runner in the footprint, a damaged rebuilding turret and Core loss before the last increment.
