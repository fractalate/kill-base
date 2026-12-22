# Rin

`defender.tres` owns the complete starting profile, optional per-level growth,
shared naginata reference and sprite frame declaration. Edit its `data.stats`
and restart a run; the active run keeps its resolved snapshot. Roster membership
and ordinary selection are explicit in `../../roster.tres` and the setting's
`scenario.defenders` pool. No starting gear is assigned.

Required direction: electric-blue Nao palette variant, shared moves and naginata,
higher Move Speed and Attack Speed. Exact numbers remain provisional:
80 HP, 240 px/s, cadence ×1.25, Power 1, Recovery 0 and pickup Reach 33.
All other starting stats are explicit. Growth (+4 HP and +1 px/s per level) is
provisional data for the existing source port, not implemented automatic leveling.
The controlled stats fixture's Recovery 3, Reach 43.5 and Power .9 are separate.

`art/rin.png` is the 24×40 pixel blue palette variant produced with the built-in
imagegen tool from Nao's sprite, then reduced with nearest-neighbor sampling to
its game frame size. It shares the same actor/movement/aim and attack paths.
Custom Rin art remains later work.

Generation prompt: “Use case: precise-object-edit. Asset type: exact 24 by 40 pixel
pixel-art game sprite palette variant named Rin. Input image is the edit target,
Nao sprite. Change ONLY red and pink clothing/hair accent pixels to electric
blue/cyan equivalents (dark red to dark blue, mid red to electric blue, highlights
to pale cyan). Preserve every pixel position, pose, face, skin, hair, outlines,
naginata/weapon, transparent alpha silhouette and native 24x40 dimensions. No
redraw, no scaling, no new details, no antialiasing, no text. Same sprite, exact
palette swap only. Save the transparent PNG.”

The generated output required the documented frame-size reduction. No new
movement animation set is introduced.
