---
id: "KB-4"
title: "Supply replaceable sprite blanks and visible fallbacks"
type: "ticket"
status: "open"
conclusion: null
epic: "KB-2"
depends_on: []
blockers: []
design_sha256:
  design/specification/assets.md: "6001fd1e93ce209d2ee4eb1d7a213f3bcf7b0bcf482aee25f795046a3038e441"
  design/specification/README.md: "fe03826fbcfcc490d83f62d53157aa78ef303d7dcf320ccc19db3110090edb3a"
---

## Overview

Provide the KB-01 art inventory independently of the live arena. Use the Pixel art table as the drawing guide.

- `design/specification/assets.md` — Pixel art
- `design/specification/README.md` — Simulation and content

## Work

Supply all 14 transparent RGBA PNGs in game/art/ at the specified paths and dimensions. Preserve existing artwork. Map sprite keys to centered frames and check size and transparency once on load. Supply a standalone preview or test scene under game/tests/. Use labeled, distinct shapes for absent, invalid or blank textures and log invalid dimensions. Keep hitboxes independent of art.

## Acceptance

All keys resolve in a clean import. Blank sprites are visible as fallbacks. A valid painted frame replaces only its fallback without changing its footprint.

## How to test

Run the preview with F6. Check each key and size against the table. Use temporary fixtures for a missing file, wrong dimensions and a painted Nao. Verify the fallback, warning and centered replacement respectively.
