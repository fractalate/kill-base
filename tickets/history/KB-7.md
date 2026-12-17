---
id: "KB-7"
title: "Fight runners with automatic attacks and collect XP and BP"
type: "ticket"
status: "open"
conclusion: null
epic: "KB-2"
depends_on: ["KB-11"]
blockers: []
design_sha256:
  design/specification/README.md: "b5b652560856548418b589965282b149b0511d9c46ef32ad2a6a147a8ab011d4"
  design/rules.md: "f73e8a7cdd37e82ec57694d4754b80090012e999719293141446212226842892"
  design/specification/playtesting.md: "b68908b28a8ce54e8d4358ab5a49b8ed88af2d9a9b56c043e5b59edcd2463383"
---

## Overview

Make both solo attack and automated cover visible. See Attack patterns, Loot and pickups and Enemy movement and contact damage.

Assume we use editable P01 values for damage, cooldowns and repair economics. Tune against the playtest without fixing final balance.

- `design/specification/README.md` — Simulation and content
- `design/rules.md` — An ordinary wave
- `design/specification/playtesting.md` — P01 | Can I save the crossing?

## Work

Give Nao a directional automatic naginata attack and both turrets independent targeting, range and cadence. Use the anchored frames from [KB-11](KB-11.md) for weapons and pickups. Draw attacks separately from sprites and keep aim and warnings readable behind roofs. Allow Nao to push runners aside at normal speed while taking eligible contact damage.

Resolve hits before deaths, then drops and collection in stable order. Resolve each death once, including simultaneous lethal hits. Leave distinct XP diamonds and BP squares at the kill site for either kill source. Update personal XP and shared BP only on pickup. Keep level offers out of P01.

## Acceptance

Turrets fire without input. Automatic attacks follow right-stick or mouse aim independently of movement without a fire button. Both kill sources yield collectible rewards. The HUD and controller agree after each pickup.

## How to test

Start P01 without moving and watch a turret kill. Strafe while aiming across the road, reverse movement and release the right stick. Confirm attacks retain direction. Repeat with mouse aim. Walk through a crowd, aim at another runner and compare drops. Leave one pair behind, then collect each separately. Repeat P03 step 2 with padded and taller frames. Compare targeting, contact hits and pickup reach. Check one credit per pickup and run a simultaneous-kill regression test.
