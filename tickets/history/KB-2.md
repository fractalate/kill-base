---
id: "KB-2"
title: "P01 — Can I save the crossing?"
type: "epic"
status: "open"
conclusion: null
epic: null
depends_on: []
blockers: []
design_sha256:
  design/specification/README.md: "b72f9cdc631d3623eedc8d887eb3310829ff8607b56d420d3433b8f6e89ef8dc"
  design/specification/playtesting.md: "797da935cd284e5114068519dd09fa1bcb55100188d8f19d6d7d9aa6ed16a8c0"
  design/specification/assets.md: "380cd4d2a41682196e9975c9175d5f80ec877bbf762f8e3874fe85f937367563"
  design/settings/urban_japan.md: "a56f8e5a9b1a19dd2105e9fa2569eea6bb7464a3edda2a5585d57f905478b19f"
  design/rules.md: "6b42980db2371b97a9dfaf184fac3e7f194cacca21466d98f66efbfcc471e442"
  design/scenarios.md: "f36cc6038b678c601ffb3f066fcca2addacc302f2b651a608a0bee73f3646197"
---

## Overview

Deliver the first playable Giant Crosswalk in Godot 4.8 stable. One player uses a gamepad or keyboard and mouse to fight alongside turrets and decide when to leave combat to save a wall. Target about three minutes for the script, with no forced timeout.

This covers the remaining design milestone KB-01 and the solo KB-02 test in Implementation order and verification. Repository ticket IDs are independent of those milestone labels. Use the existing game/ skeleton. Defer P02, equipment offers, upgrades, music, exports, the full timeline and final outcomes. Test defeat is provisional.

Assume we use editable P01 values for damage, cooldowns and repair economics. Tune against the playtest without fixing final balance.

- `design/specification/README.md` — Simulation and content
- `design/specification/playtesting.md` — P01 | Can I save the crossing?
- `design/specification/assets.md` — Pixel art
- `design/settings/urban_japan.md` — Giant crosswalk
- `design/rules.md` — An ordinary wave
- `design/scenarios.md` — A breach in the wall

## Work

Build one real arena with a seeded test preset. Prefer the order below. KB-3 and KB-4 can start together. After the arena exists, movement and runner pressure can proceed independently. Integrate artwork in KB-10. Each child lists only current blockers.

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
2. Strafe with the left stick or WASD. Aim across the street with the right stick or mouse. Check runners funnel through street gaps without clipping building corners. Reverse movement while keeping attacks aimed across the road and collect both drops. Check automatic attacks, personal XP and shared BP.
3. Stand by the damaged barricade, hold the repair shoulder button or E while aiming and release halfway. HP rises, BP falls, attacks continue and repairs persist.
4. Let the marked wall fall. Cross the rubble and watch enemies cross. Rebuild from the edge. Yellow progress becomes a solid barrier only at full HP.
5. Trigger Core loss in the test menu. Check that combat continues but repairs stop. Restart and confirm the initial state returns.
