---
id: "KB-3"
title: "Launch the Crosswalk arena and restart a seeded run"
type: "ticket"
status: "closed"
conclusion: Done
epic: "KB-2"
depends_on: []
blockers: []
design_sha256:
  design/specification/README.md: "fe03826fbcfcc490d83f62d53157aa78ef303d7dcf320ccc19db3110090edb3a"
  design/specification/playtesting.md: "797da935cd284e5114068519dd09fa1bcb55100188d8f19d6d7d9aa6ed16a8c0"
  design/settings/urban_japan.md: "da3baae50bf78d03d02369b8e57069d55be874c020a506a94f1e33f56b88be51"
  design/specification/assets.md: "6001fd1e93ce209d2ee4eb1d7a213f3bcf7b0bcf482aee25f795046a3038e441"
---

## Overview

Give P01 a playable space and a repeatable starting state. See also One run and Desktop checks.

- `design/specification/README.md` — Simulation and content
- `design/specification/playtesting.md` — P01 | Can I save the crossing?
- `design/settings/urban_japan.md` — Giant crosswalk
- `design/specification/assets.md` — Pixel art

## Work

Replace the static title in game/scenes/main.tscn with a P01 selector showing build ID and seed. Bind menu navigation, confirm, cancel and the test menu through Godot input actions for gamepad and keyboard. Set visible initial focus, restore focus on return and show device prompts. Load scenes/run.tscn with a Node2D world, CanvasLayer HUD and a RunController. Use Godot 4.8 GDScript and Compatibility. Keep game/ self-contained.

Define bounds, lanes, spawn points and footprints in content/crosswalk/. Draw a striped intersection with signals, a central command vehicle, four short barricades with gaps, two turrets and Nao. Start with labeled shapes. Use a native 1280 × 720 world and viewport, 80 × 45 tiles of 16 pixels, integer display scaling, letterboxing and nearest filtering. Keep the camera at 1:1 and draw art at its intended size.

Give the controller sole ownership of run state, a fixed-tick clock and restart. Reset by recreating the run from preset data. Keep HUD read-only. Only solo P01 pauses for the test menu. Multiplayer menus must leave shared simulation ticks and timers running, including during controller disconnects.

## Acceptance

The whole intersection and clock are visible. Selection, test menu and restart work with a gamepad alone after F5 and with keyboard and mouse alone. Neither path requires the design link. Restart retains the seed, resets time and leaves one world and HUD.

## How to test

Import game/project.godot, press F5 and use only the pad to select P01, open and cancel the test menu, then restart. Repeat with the pad unplugged using keyboard and mouse. Compare 1280 × 720, 1920 × 1080 and a taller window. Count the buildings, check margins and restart twice. Confirm the timer starts at zero each time.

## Verification

The user approved the arena scale and appearance in P01.3 (seed 1042) and confirmed closure.

- Linux x86_64, Godot 4.8.stable.official.6b1d9928d. Clean standalone import and headless launch passed without design/.
- Checked keyboard and mouse navigation on a virtual display, including 1280 × 720, 1920 × 1080 and letterboxing at 1280 × 900.
- `godot --headless --path game -s tests/p01_menu.gd` passed with synthetic gamepad buttons. Checked selection, pause, cancel, focus, two restarts, seed, timer and single world/HUD.
- The headless menu test also verified that the simulation and displayed clock advance while the menu is open in a simulated multiplayer session.
- Physical controller, Windows and macOS remain unverified.

## Resolution

Delivered the native 1280 × 720 Crosswalk arena, preset selector, run clock and seeded restart.
