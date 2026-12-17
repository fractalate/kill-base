---
id: KB-1
title: "Bootstrap the Kill Base Godot 4.8 project"
type: ticket
status: closed
conclusion: Done
epic: null
depends_on: []
blockers: []
design_sha256:
  design/specification/README.md: "652ee91e63308e43bef2464480be9af714e1b76d1787ec2528a785f516283476"
  design/specification/playtesting.md: "49f7a4ef1e1fcf857faeac2403a9f248f66f5e7f188cc1b579e5b245a41ce1cb"
---

## Overview

Provide a commit-ready, editable Kill Base skeleton that opens and runs in Godot 4.8 stable from a clean checkout. This covers only the project setup portion of design milestone KB-01. Arena art, movement, input, gameplay, exports and the P01 playtest are out of scope.

- `design/specification/README.md` — Tools and delivery, Implementation order and verification. Use the owner's 4.8 stable standard editor with GDScript and Compatibility for the 2D desktop project.
- `design/specification/playtesting.md` — Each delivery, Desktop checks. Target the same source on Windows, Linux and macOS.

## Work

1. Put `project.godot` in `game/` to keep the read-only design link, tickets and tooling outside Godot's resource tree. Name the project Kill Base. Set `res://scenes/main.tscn` as the startup scene with a Node2D root and a simple visible Kill Base label. Create other folders as content needs them.
2. Preserve the existing `/design` ignore rule. Ignore Godot's generated cache and local build output. Keep required source metadata under version control.
3. Add the standard MIT text to root `LICENSE`. Proposed attribution is “Copyright (c) 2026 Kill Base contributors”.
4. Write a short root `README.md` describing the project, editor requirement, import path, F5 behavior and license. Keep project files and docs focused on current behavior. Leave development history to tickets and Git.

## Acceptance

- A fresh checkout without the design link imports and launches without missing resources, platform-specific paths, plugins or manual scene setup.
- The startup window displays Kill Base. Reopening the project requires no source changes.
- The README instructions reproduce that result. The MIT license is complete and the proposed commit excludes generated files and external design material.

## How to test

1. From a clean copy of the proposed source, record the exact editor build with `godot --version`. Run `godot --headless --path game --import` and `godot --headless --path game --quit-after 2`. Expect successful exits and no resource or startup errors.
2. Follow the README in Godot 4.8 stable. Import `game/project.godot`, press F5 and check the label. Stop, reopen and repeat.
3. Check `git status --short` against the proposed file set after import. Expect no cache files or unexpected changes. Record results by OS and mark unrun checks unverified.

## Verification

Linux x86_64, Godot 4.8.stable.official.6b1d9928d, Compatibility renderer. Clean source without design/ passed headless import and two-frame launch after installing the container's missing font library. F5 displayed the centered title in a virtual display on both initial open and reopen. The virtual machine lacked audio hardware, so Godot used dummy audio. The project includes the editor-generated configuration header. Final clean headless checks left the source unchanged and generated cache ignored. Windows and macOS remain unverified.

The user confirmed that Godot displayed “Kill Base” without startup errors and approved closure.

## Resolution

Completed the Godot 4.8 project skeleton, MIT license, README and Git ignore rules.
