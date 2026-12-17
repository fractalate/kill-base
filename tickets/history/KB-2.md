---
id: "KB-2"
title: "P01 — Can I save the crossing?"
type: "epic"
status: "closed"
conclusion: "Done"
epic: null
depends_on: []
blockers: []
design_sha256:
  design/specification/README.md: "b5b652560856548418b589965282b149b0511d9c46ef32ad2a6a147a8ab011d4"
  design/specification/playtesting.md: "b68908b28a8ce54e8d4358ab5a49b8ed88af2d9a9b56c043e5b59edcd2463383"
  design/specification/assets.md: "8199a3a834e93bae137f9af6512e262f2fb900617b6903f4ce0d1ac01fb16bf3"
  design/settings/urban_japan.md: "a56f8e5a9b1a19dd2105e9fa2569eea6bb7464a3edda2a5585d57f905478b19f"
  design/rules.md: "4f7e43200b8cc01401934fbc7bbdd4fa3a27ace3b736f6ae822dadff5a63317b"
  design/scenarios.md: "f36cc6038b678c601ffb3f066fcca2addacc302f2b651a608a0bee73f3646197"
---

## Overview

Deliver the first playable Giant Crosswalk in Godot 4.8 stable. One player uses a gamepad or keyboard and mouse to fight alongside turrets and decide when to leave combat to save a wall. Target about three minutes for the script, with no forced timeout.

This covers the remaining design milestone KB-01 and the solo KB-02 test in Implementation order and verification. Repository ticket IDs are independent of those milestone labels. Use the existing game/ skeleton. Defer P02, equipment offers, upgrades, music, exports, the full timeline and final outcomes. Test defeat is provisional.

Assume we use editable P01 values for damage, cooldowns and repair economics. Tune against the playtest without fixing final balance.

- `design/specification/README.md` — Simulation and content
- `design/specification/playtesting.md` — P01 | Can I save the crossing?
- `design/specification/assets.md` — Urban Japan MVP pixel art
- `design/settings/urban_japan.md` — Giant crosswalk
- `design/rules.md` — An ordinary wave
- `design/scenarios.md` — A breach in the wall

## Work

Build one real arena with a seeded test preset. Prefer the order below. KB-3 and KB-4 can start together. After the arena exists, movement and runner pressure can proceed independently. Complete the separate [P03 epic](KB-11.md) before KB-7. It brings all 16 sprite drawings and gradual offscreen runner entry into scope before combat. KB-10 checks the integrated result. Each child lists only current blockers.

1. [KB-3 — Launch the Crosswalk arena and restart a seeded run](KB-3.md)
2. [KB-4 — Supply replaceable sprite blanks and visible fallbacks](KB-4.md)
3. [KB-5 — Control Nao with twin sticks or keyboard and mouse](KB-5.md)
4. [KB-6 — Send repeatable melee runners against the base](KB-6.md)
5. [KB-7 — Fight runners with automatic attacks and collect XP and BP](KB-7.md)
6. [KB-8 — Repair damaged defenses while fighting and test Core loss](KB-8.md)
7. [KB-9 — Rebuild a breach and safely restore collisions](KB-9.md)
8. [KB-10 — Integrate and playtest the three-minute P01 preset](KB-10.md)

## Acceptance

Both control schemes must independently support every step from the first menu through restart. The user can identify threats, collect rewards, spend BP while attacking, reopen and reseal a route, survive Core loss and restart cleanly. Validate the combined behavior with the user before concluding Done.

## How to test

Run the script twice with the same seed. After F5 use only the gamepad for the first pass. For the second pass disconnect the pad and use keyboard and mouse. Allow about three minutes per pass.

1. Import game/project.godot, press F5 and choose P01 with the device under test. Note build and seed. Locate Nao, command vehicle, barricades and a firing turret before moving.
2. Strafe with the left stick or WASD. Aim across the street with the right stick or mouse. Watch runners enter gradually from offscreen and check they funnel through street gaps without clipping building corners. Reverse movement while keeping attacks aimed across the road and collect both drops. Check automatic attacks, personal XP and shared BP.
3. Stand by the damaged barricade, hold the repair shoulder button or E while aiming and release halfway. HP rises, BP falls, attacks continue and repairs persist.
4. Let the marked wall fall. Cross the rubble and watch enemies cross. Rebuild from the edge. Yellow progress becomes a solid barrier only at full HP.
5. Trigger Core loss in the test menu. Check that combat continues but repairs stop. Restart and confirm the initial state returns.

## Verification

The user accepted the integrated P01.14 playtest in [KB-10](KB-10.md) and explicitly approved closing the epic. All ten child tickets are Done, including [KB-20](KB-20.md) and [KB-21](KB-21.md).

## Resolution

Delivered the solo Giant Crosswalk playtest with combat, pickups, repair, breach reconstruction, Core loss and restart. The destroyed Core artwork remains a standalone follow-up in [KB-22](KB-22.md).
