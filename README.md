# Terraform Terrain Staging v0.4

Build a 3D platform stage, press PLAY, run around in it. Godot 4.3, GL Compatibility renderer.

Open: Godot 4.3 > Import > pick `project.godot` > press F5.

## Editor
- Top bar: parts. "Parts" opens the full list (Terrain, Items, Enemies, Gizmos).
- Build: tap to place, drag to paint a row. Tap the top or side of a block to build onto it.
- Up / Down: the height the grid sits at when you tap open space.
- Move: tap a part, then use the X / Y / Z arrows. Size + and - make it longer or shorter.
- Turn: rotates a slope, enemy or start pad. On a spark box it changes what the box gives.
- View: Angled, Top, Side. Two fingers pan, pinch and twist the camera. Mouse: right-drag turns, wheel zooms.
- Gamepad: left stick moves the cursor, right stick turns the camera, A place, B erase, X/Y height, LB/RB next part, Start play.

## New in v0.3 / v0.4
- Rift gates (walk into one, come out at its partner; Turn picks pair A-D), suit keys and key doors (heart, spade, diamond, club),
  power switch (bricks and coins swap for 8 seconds), power block (knocks out enemies on the ground).
- Extrude tool (tap a face, the whole flat area pulls out one block) and Scale + / - in the Move panel.
- Blocks are plain cubes with small baked images; buried blocks are skipped. Part limit 3000 (60 enemies), shown in the top bar.
- Browser build in `docs/` (GitHub Pages): https://houawanych-pixel.github.io/terraform-terrain-staging/

## Play
- Touch: stick on the left, Jump / Twirl / Pound / Fire on the right, drag anywhere else to turn the camera.
- Keys: WASD move, Space jump, Shift twirl, C pound, J fire, Q/E turn camera.
- Twirl: higher floaty jump, and the only safe way to land on a Bramble.
- Pound (in the air): smashes bricks below when grown.
- Fire (with the Ember core): melts ice blocks and frozen coins, burns enemies.

## Tests
`godot --headless --path . -- --selftest` runs 86 checks (editor, save/load, every move, block, item and enemy, and a full run of the sample stage).

## Credits
- Hero: the owner's own Hova model (`assets/hero/hl_hova.glb`, Tripo 78-bone rig).
- Hero animation: baked clips from Quaternius' Universal Animation Library 1 & 2 (CC0), same data and player as chronicle-clash-mg3d (`assets/anim/`).
- Fallback hero and sound effects: Kenney Starter Kit 3D Platformer (see assets/KENNEY_LICENSE.md).
- Everything else is made in code for this project.
