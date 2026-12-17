---
id: "KB-9"
title: "Rebuild a breach and safely restore collisions"
type: "ticket"
status: "closed"
conclusion: "Done"
epic: "KB-2"
depends_on: []
blockers: []
design_sha256:
  design/specification/README.md: "b5b652560856548418b589965282b149b0511d9c46ef32ad2a6a147a8ab011d4"
  design/rules.md: "4f7e43200b8cc01401934fbc7bbdd4fa3a27ace3b736f6ae822dadff5a63317b"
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

## Design feedback

The Destroyed buildings rule in `design/rules.md` calls for displacement on completion but leaves a fully obstructed perimeter unspecified. Proposed fallback when no safe placement is found for every occupant is to leave the site passable, preserve the remaining BP and prompt the player to clear the site. Holding repair retries on the next increment.

## Verification

The user confirmed the structure came back and requested closure. Displacement and turret reactivation passed automated checks without separate manual confirmation. Build P01.11, seed 1042, Godot 4.8 stable on Linux. Clean import, eleven headless suites and the OpenGL viewport checks passed. The menu test initially compared a restart to the new breach location. It now checks the original P03 spawn on both restarts.

Keyboard and simulated gamepad tests covered crossing one increment short, enemy damage, two footprint sizes, bounds, simultaneous displacement, blocked exits, contact cooldowns, turret activation and Core loss. Rebuilding preserves the original body and its metadata. Actual level upgrades and specialization gameplay remain outside P01.

In P03 use B or D-pad down for the west breach with 24 BP. Space or B / Circle sends a runner. C or right stick click switches to the destroyed turret. Verify the yellow bar, safe displacement, renewed blocking and turret fire with a physical gamepad. Repeat in live P01 at the west wall marked BREACH TEST.

## Resolution

Reconstruction keeps rubble passable until full HP, then clears occupants and restores collision and operation. Core loss stops rebuilding.
