---
id: "KB-6"
title: "Send repeatable melee runners against the base"
type: "ticket"
status: "open"
conclusion: null
epic: "KB-2"
depends_on: ["KB-3"]
blockers: []
design_sha256:
  design/specification/README.md: "fe03826fbcfcc490d83f62d53157aa78ef303d7dcf320ccc19db3110090edb3a"
  design/rules.md: "b23c921d218d55769a2d466ce300dcfb6e3884455fde7b4b65619248077d05fd"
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

The same seed and inputs reproduce arrivals. Runners damage structures and Nao, block each other and can cross a destroyed wall. Simultaneous contact cannot bypass immunity.

## How to test

Run P01 twice without input and compare spawn ticks and first damage events. Exercise a crowded contact and a low-HP barricade in deterministic tests. Confirm one initial hit, delayed repeat hits, passable rubble and a clean restart after defeat with each input scheme.
