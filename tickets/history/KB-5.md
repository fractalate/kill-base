---
id: "KB-5"
title: "Control Nao with twin sticks or keyboard and mouse"
type: "ticket"
status: "closed"
conclusion: Done
epic: "KB-2"
depends_on: []
blockers: []
design_sha256:
  design/settings/urban_japan.md: "a56f8e5a9b1a19dd2105e9fa2569eea6bb7464a3edda2a5585d57f905478b19f"
  design/specification/README.md: "b72f9cdc631d3623eedc8d887eb3310829ff8607b56d420d3433b8f6e89ef8dc"
  design/specification/playtesting.md: "797da935cd284e5114068519dd09fa1bcb55100188d8f19d6d7d9aa6ed16a8c0"
  design/specification/assets.md: "380cd4d2a41682196e9975c9175d5f80ec877bbf762f8e3874fe85f937367563"
  design/rules.md: "6b42980db2371b97a9dfaf184fac3e7f194cacca21466d98f66efbfcc471e442"
---

## Overview

Make the solo controls testable before combat. See One run and Desktop checks.

- `design/specification/README.md` — Simulation and content
- `design/specification/playtesting.md` — P01 | Can I save the crossing?
- `design/specification/assets.md` — Pixel art
- `design/rules.md` — An ordinary wave

## Work

Use a player-indexed input adapter for left-stick movement and right-stick aim alongside WASD and mouse aim. Filter each stick independently with a radial dead zone. Preserve the last valid aim when the right stick centers. Prevent idle mouse coordinates and stick noise from overriding intentional input. Cap diagonal speed, enforce bounds and solid footprints and draw an aim marker independently of horizontal facing. Show prompts for the active controls. On disconnect or focus loss clear held actions and movement. Offer rejoin into the same player slot without spawning another Defender.

## Acceptance

With either setup Nao can reach each approach through gaps, cannot walk through intact walls and aims independently of motion. Window scaling preserves cursor alignment.

## How to test

Run P01 with a gamepad. Circle the Core with the left stick while holding right-stick aim across the road. Release each stick separately and check for drift or aim snapping. Disconnect while moving and reconnect. Verify one responsive Nao. Repeat with keyboard and mouse. Walk diagonally past the Core while aiming behind Nao. Try each wall and gap and walk against all eight surrounding buildings. Resize to a letterboxed window, aim at each corner and move the pointer onto Nao. Switch focus while moving and return. Check for stuck keys and aim jumps.

## Verification

P01.4, seed 1042. The user confirmed movement with keyboard and mouse and a physical gamepad, and reported that collisions feel good. Initial tuning uses 192 pixels per second and a 0.22 radial dead zone per stick. The eight rooftop footprints are solid.

- Linux x86_64, Godot 4.8.stable.official.6b1d9928d. Clean import and startup passed. Checked keyboard movement and mouse direction in a virtual display at 1280 × 720 and with letterboxing at 1280 × 900.
- `godot --headless --path game -s tests/p01_controls.gd` passed. Covered diagonal speed, aim retention, synthetic sticks, focus loss, simulated disconnect and rejoin, walls, a gap, the Core, a turret, a rooftop and map bounds.
- `godot --headless --path game -s tests/p01_menu.gd` passed for menu, restart and shared clock behavior.
- The headless test verified the native 80 × 45 grid and collisions against all eight buildings. Physical disconnect/rejoin, high-DPI hardware, Windows and macOS remain unverified.

## Design feedback

The native canvas and eight solid buildings match the specification. The user confirmed that the narrow seams within each block are intentionally impassable for Nao. Nao’s 24-pixel footprint fits the streets but cannot enter a 16-pixel seam. The headless test verified both cases.

## Resolution

Done. The user validated both control schemes and accepted the building collisions and street layout.
