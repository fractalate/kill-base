---
id: "KB-8"
title: "Repair damaged defenses while fighting and test Core loss"
type: "ticket"
status: "open"
conclusion: null
epic: "KB-2"
depends_on: ["KB-7"]
blockers: []
design_sha256:
  design/specification/README.md: "b5b652560856548418b589965282b149b0511d9c46ef32ad2a6a147a8ab011d4"
  design/rules.md: "f73e8a7cdd37e82ec57694d4754b80090012e999719293141446212226842892"
  design/specification/playtesting.md: "b68908b28a8ce54e8d4358ab5a49b8ed88af2d9a9b56c043e5b59edcd2463383"
  design/scenarios.md: "f36cc6038b678c601ffb3f066fcca2addacc302f2b651a608a0bee73f3646197"
---

## Overview

Make the tradeoff between fighting and maintenance playable. See The base and The Core falls mid-wave.

Assume we use editable P01 values for damage, cooldowns and repair economics. Tune against the playtest without fixing final balance.

- `design/specification/README.md` — Simulation and content
- `design/rules.md` — An ordinary wave
- `design/specification/playtesting.md` — P01 | Can I save the crossing?
- `design/scenarios.md` — A breach in the wall

## Work

Start one barricade damaged. Indicate the selected nearby structure and display the active repair binding. Map repair to a shoulder button (proposed right bumper, RB/R1) and E. While stationary and holding repair, apply incremental repairs after collection. Couple each HP gain and shared BP charge, cap HP and refuse unaffordable increments. Keep time, aiming and attacks live. Show green damage bars and feedback for insufficient BP.

Add a gamepad- and keyboard-accessible P01 test menu action for Core loss using the same destruction logic as enemy damage. Cancel maintenance immediately and disable further repairs and reconstruction. Preserve surviving defenses and retarget runners.

## Acceptance

Releasing repair, disconnecting the active device or moving stops spending and keeps earned HP. Damage alone does not interrupt. Loss of the Core blocks maintenance without ending combat.

## How to test

Collect BP, hold the shoulder button beside the damaged wall while aiming and release halfway. Compare HP and BP. Replay P03 step 2 with taller and padded frames and confirm identical repair reach. Disconnect during a hold and verify spending stops. Repeat with E and mouse aim. Repeat while moving, taking a hit and out of BP. Trigger Core loss mid-hold. Verify no further spending or healing, continued turret fire and restored maintenance after restart.
