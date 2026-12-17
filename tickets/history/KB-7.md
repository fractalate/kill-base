---
id: "KB-7"
title: "Fight runners with automatic attacks and collect XP and BP"
type: "ticket"
status: "closed"
conclusion: "Done"
epic: "KB-2"
depends_on: []
blockers: []
design_sha256:
  design/specification/README.md: "b5b652560856548418b589965282b149b0511d9c46ef32ad2a6a147a8ab011d4"
  design/rules.md: "4f7e43200b8cc01401934fbc7bbdd4fa3a27ace3b736f6ae822dadff5a63317b"
  design/specification/playtesting.md: "b68908b28a8ce54e8d4358ab5a49b8ed88af2d9a9b56c043e5b59edcd2463383"
  design/specification/assets.md: "8199a3a834e93bae137f9af6512e262f2fb900617b6903f4ce0d1ac01fb16bf3"
  design/settings/urban_japan.md: "a56f8e5a9b1a19dd2105e9fa2569eea6bb7464a3edda2a5585d57f905478b19f"
---

## Overview

Make both solo attack and automated cover visible. See Attack patterns, Loot and pickups and Enemy movement and contact damage.

Assume we use editable P01 values for damage, cooldowns and repair economics. Tune against the playtest without fixing final balance.

- `design/specification/README.md` — Simulation and content
- `design/rules.md` — An ordinary wave
- `design/specification/playtesting.md` — P01 | Can I save the crossing?
- `design/specification/assets.md` — Urban Japan MVP pixel art
- `design/settings/urban_japan.md` — Nao’s wide naginata arc

## Work

Give Nao a directional automatic naginata attack and both turrets independent targeting, range and cadence. Use the anchored frames from [KB-11](KB-11.md) for weapons and pickups. Draw attacks separately from sprites and keep aim and warnings readable behind roofs. Allow Nao to push runners aside at normal speed while taking eligible contact damage.

Resolve hits before deaths, then drops and collection in stable order. Resolve each death once, including simultaneous lethal hits. Leave distinct XP diamonds and BP squares at the kill site for either kill source. Update personal XP and shared BP only on pickup. Keep level offers out of P01.

## Acceptance

Turrets fire without input. Automatic attacks follow right-stick or mouse aim independently of movement without a fire button. Both kill sources yield collectible rewards. The HUD and controller agree after each pickup.

## How to test

Start P01 without moving and watch a turret kill. Strafe while aiming across the road, reverse movement and release the right stick. Confirm attacks retain direction. Repeat with mouse aim. Walk through a crowd, aim at another runner and compare drops. Leave one pair behind, then collect each separately. Repeat P03 step 2 with padded and taller frames. Compare targeting, contact hits and pickup reach. Check one credit per pickup and run a simultaneous-kill regression test.

## Design feedback

The Enemy attacks and cover section of `design/rules.md` describes incoming projectiles. Please specify whether allied defenses block friendly turret fire and Nao’s sweep. P01 provisionally checks the ground segment to each target against all standing foundations except the firing turret. Roof art and rubble provide no cover. A blocked target takes no damage and friendly structures take no damage.

## Verification

The user accepted KB-7 after testing the 33-pixel pickup radius and animated collection. Build P01.9, seed 1042, Godot 4.8 stable on Linux. Clean import, nine headless suites and OpenGL rendering checks passed. Two unattended runs matched through defeat at tick 1736 with 24 arrivals. Tests cover independent turret fire, destroyed turrets, mouse strafing, simulated right-stick release, multi-target sweeps, contact through a packed crowd, simultaneous lethal hits, distinct pickup credit, restart and P03 frame parity.

Use P01 for the live combat and collection checks above. In P03 press K or click the left stick, aim right and replay with F or LB to cycle frames. The editable starting values are a 120-degree sweep every 42 ticks, turret shots every 94 ticks and 33 pixels of pickup reach. Each kill leaves 5 XP and 2 BP. Entering reach credits the reward once and starts a quarter-second flight toward Nao, tracking her as she moves.

## Resolution

Nao and both turrets attack automatically. Each defeated runner drops personal XP and shared BP. Pickups credit once within 33 pixels and fly toward Nao as she moves.
