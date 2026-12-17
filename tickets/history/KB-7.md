---
id: "KB-7"
title: "Fight runners with automatic attacks and collect XP and BP"
type: "ticket"
status: "open"
conclusion: null
epic: "KB-2"
depends_on: ["KB-5", "KB-6"]
blockers: []
design_sha256:
  design/specification/README.md: "fe03826fbcfcc490d83f62d53157aa78ef303d7dcf320ccc19db3110090edb3a"
  design/rules.md: "b23c921d218d55769a2d466ce300dcfb6e3884455fde7b4b65619248077d05fd"
  design/specification/playtesting.md: "797da935cd284e5114068519dd09fa1bcb55100188d8f19d6d7d9aa6ed16a8c0"
---

## Overview

Make both solo attack and automated cover visible. See Attack patterns, Loot and pickups and Enemy movement and contact damage.

Assume we use editable P01 values for damage, cooldowns and repair economics. Tune against the playtest without fixing final balance.

- `design/specification/README.md` — Simulation and content
- `design/rules.md` — An ordinary wave
- `design/specification/playtesting.md` — P01 | Can I save the crossing?

## Work

Give Nao a directional automatic naginata attack and both turrets independent targeting, range and cadence. Draw attacks separately from sprites. Allow Nao to push runners aside at normal speed while taking eligible contact damage.

Resolve hits before deaths, then drops and collection in stable order. Resolve each death once, including simultaneous lethal hits. Leave distinct XP diamonds and BP squares at the kill site for either kill source. Update personal XP and shared BP only on pickup. Keep level offers out of P01.

## Acceptance

Turrets fire without input. Automatic attacks follow right-stick or mouse aim independently of movement without a fire button. Both kill sources yield collectible rewards. The HUD and controller agree after each pickup.

## How to test

Start P01 without moving and watch a turret kill. Strafe while aiming across the road, reverse movement and release the right stick. Confirm attacks retain direction. Repeat with mouse aim. Walk through a crowd, aim at another runner and compare drops. Leave one pair behind, then collect each separately. Check one credit per pickup and run a simultaneous-kill regression test.
