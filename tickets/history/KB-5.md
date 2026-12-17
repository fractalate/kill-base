---
id: "KB-5"
title: "Control Nao with twin sticks or keyboard and mouse"
type: "ticket"
status: "open"
conclusion: null
epic: "KB-2"
depends_on: ["KB-3"]
blockers: []
design_sha256:
  design/specification/README.md: "fe03826fbcfcc490d83f62d53157aa78ef303d7dcf320ccc19db3110090edb3a"
  design/specification/playtesting.md: "797da935cd284e5114068519dd09fa1bcb55100188d8f19d6d7d9aa6ed16a8c0"
  design/specification/assets.md: "6001fd1e93ce209d2ee4eb1d7a213f3bcf7b0bcf482aee25f795046a3038e441"
  design/rules.md: "b23c921d218d55769a2d466ce300dcfb6e3884455fde7b4b65619248077d05fd"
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

Run P01 with a gamepad. Circle the Core with the left stick while holding right-stick aim across the road. Release each stick separately and check for drift or aim snapping. Disconnect while moving and reconnect. Verify one responsive Nao. Repeat with keyboard and mouse. Walk diagonally past the Core while aiming behind Nao. Try each wall and gap. Resize to a letterboxed window, aim at each corner and move the pointer onto Nao. Switch focus while moving and return. Check for stuck keys and aim jumps.
