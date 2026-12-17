---
id: "KB-4"
title: "Supply replaceable sprite blanks and visible fallbacks"
type: "ticket"
status: "closed"
conclusion: Done
epic: "KB-2"
depends_on: []
blockers: []
design_sha256:
  design/specification/assets.md: "380cd4d2a41682196e9975c9175d5f80ec877bbf762f8e3874fe85f937367563"
  design/specification/README.md: "b72f9cdc631d3623eedc8d887eb3310829ff8607b56d420d3433b8f6e89ef8dc"
---

## Overview

Provide the KB-01 art inventory independently of the live arena. Use the Pixel art table as the drawing guide.

- `design/specification/assets.md` — Pixel art
- `design/specification/README.md` — Simulation and content

## Work

Supply all 14 RGBA PNGs with starter pixel art and transparent backgrounds in game/art/ at the specified paths and dimensions. Preserve existing artwork. Map sprite keys to centered frames and check size and transparency once on load. Supply a standalone preview or test scene under game/tests/. Use labeled, distinct shapes for absent, invalid or blank textures and log invalid dimensions. Keep hitboxes independent of art.

## Acceptance

All keys resolve in a clean import. Blank sprites are visible as fallbacks. Each starter frame is replaceable independently without changing its footprint.

## How to test

Run the preview with F6. Check each key and size against the table. Use temporary fixtures for a missing file, wrong dimensions and a painted Nao. Verify the fallback, warning and centered replacement respectively.

## Verification

The user ran the standalone preview scene and confirmed all 14 starter sprites were visible.

Godot 4.8 stable on Linux passed clean import and preview launch. Verified the 14 RGBA PNGs and tested missing, wrong-size and painted replacements in isolation. The painted Nao frame appeared centered. The two warnings in `tests/sprite_catalog_test.gd` are deliberate. The updated perspective specification lists 16 example frames with revised heights. This preview covers the original 14 starter frames.

## Resolution

Done. The 14 starter sprites and standalone preview are validated. The expanded perspective artwork and live arena integration remain separate work.
