---
id: "KB-6"
title: "Send repeatable melee runners against the base"
type: "ticket"
status: "closed"
conclusion: Done
epic: "KB-2"
depends_on: []
blockers: []
design_sha256:
  design/specification/README.md: "b72f9cdc631d3623eedc8d887eb3310829ff8607b56d420d3433b8f6e89ef8dc"
  design/rules.md: "6b42980db2371b97a9dfaf184fac3e7f194cacca21466d98f66efbfcc471e442"
  design/specification/playtesting.md: "797da935cd284e5114068519dd09fa1bcb55100188d8f19d6d7d9aa6ed16a8c0"
---

## Overview

Create pressure on the defenses. See Enemy targeting and Enemy movement and contact damage.

Assume we use editable P01 values for damage, cooldowns and repair economics. Tune against the playtest without fixing final balance.

- `design/specification/README.md` — Simulation and content
- `design/rules.md` — An ordinary wave
- `design/specification/playtesting.md` — P01 | Can I save the crossing?

## Work

Add editable runner definitions and two street spawn entries to the preset. Validate IDs, lane references, timing and positive spacing. Dispatch each due entry once and log seed and ordered events. Use lane waypoints, ground collision and target priorities for obstacles, nearby Defender and Core, with remaining targets after Core loss.

Resolve movement before melee and contact damage. Apply short global immunity and per-runner contact cooldowns. Show player and Core HP, building levels and damaged bars. At zero building HP mark passable inactive rubble. Provide a test defeat screen with restart focused for gamepad and keyboard when Nao dies without revival.

## Acceptance

The same seed and inputs reproduce arrivals. Runners damage structures and Nao, block each other and can cross a destroyed wall. Simultaneous contact cannot bypass immunity. Runners must follow the streets around all eight solid buildings without cutting through corners.

## How to test

Run P01 twice without input and compare spawn ticks and first damage events. Send runners toward targets across building corners and verify their full footprints remain outside the buildings. Exercise a crowded contact and a low-HP barricade in deterministic tests. Confirm one initial hit, delayed repeat hits, passable rubble and a clean restart after defeat with each input scheme.

## Verification

The user confirmed that melee runners target Nao and buildings, damage the base, destroy structures and trigger defeat when Nao dies. Restart worked.

Godot 4.8 stable on Linux passed clean import, launch, movement, menu and runner tests. Two unattended runs produced identical event logs. `godot --headless --path game --fixed-fps 60 -s tests/p01_runners.gd` checked wave validation, dispatch, runner blocking, contact timing, rubble traversal, routing around all eight buildings, defeat and keyboard and simulated gamepad restarts. Physical gamepad restart and other operating systems remain unverified.

## Design feedback

Under Enemy targeting in `design/rules.md`, the priority order is configurable. P01 runners attack blocking defenses en route to the Core, pursue Nao within 96 pixels and hunt her anywhere after Core loss. P01 damage and cooldowns are provisional. Revisit balance after KB-7 adds counterattacks.

## Resolution

Done. P01.5 supports repeatable melee waves, structural damage, defeat and restart.
