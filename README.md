# Drago's Time to Shine

A dragon care and breeding game for kids, made with Godot 4.6.1. This is the new game, started over in December 2026.

- This folder is the game: the den in live 3D. Open `project.godot` in Godot.
- `dragon-generator/project/` is a separate Godot project: the screen for making and changing dragons. It is not part of the den yet.
- The old game, with all its code, art and documents, is on the branch `archive/old-game`.

## The den

The den in live 3D, with any dragon from the generator. Godot 4.6.1, offline.
Look after the dragon from above, press Build to place rocks on a grid, or press Run! and play as the dragon: run, jump, glide.

**Controls.** Den: tap to walk, tap the dragon to pet it, Feed, Groom, New (another random dragon). Running: left thumb steers and the camera follows behind the dragon; pulling the stick back turns the dragon round; right thumb looks around, Jump (hold it to glide). Building: tap a square to place the chosen rock or drag one out of the menu, drag a placed rock to move it, tap it to turn or remove it, drag the ground to look around. Keyboard: WASD or arrows, space, V switches the view, B builds, R turns, Delete removes, drag to look.

- `scripts/den.gd` the game: care, berries, input. `hero.gd` running, jumping, gliding. `den_camera.gd` both views and the flight between them. `world.gd` builds the den. `hud.gd` buttons, bars, stick, English and German.
- `scripts/builder.gd` base building: the grid (`CELL`, `AREA`), which squares are open, the rocks (`PIECES`), moving, saving to `user://den_base.json`. A new rock needs a shape in `world_export.py`, a line in `PIECES`, a name and button in `hud.gd`, and its menu picture from `tools/shoot_pieces.gd`.
- `scripts/dragon_model.gd` builds a dragon and its 33 bones from its genes. `dragon_motion.gd` moves the bones. There are no recorded animations: feet are planted on the ground and everything follows from speed, turning and falling, so new parts and changed bodies move by themselves.
- `scripts/dragon_genes.gd` and `dragon_palette.gd` come from the generator, unchanged. The same genes give the same dragon.
- `shaders/` make the look, a sharp early-2000s 3D platformer: `dragon` and `world` paint in four tones per colour that melt softly into each other, `ink` draws thin outlines, `screen` smooths the edges. To make the shading softer or harder, change the `smoothstep` ranges in `tone_of` (dragon) and `light` (world).
- The 3D picture (`View` in `main.tscn`) has its own resolution, `SHARPNESS` in `den.gd`; it steps down by itself when a device cannot keep up. `hud.gd` draws the menu over it in full screen resolution, with colours at the top of the file.
- Feel: `RUN`, `JUMP`, `GRAVITY_*`, `GLIDE_*` at the top of `hero.gd`; `RIDE_DISTANCE`, `RIDE_PITCH`, `DEN_SCALE`, and `FOLLOW*` for how eagerly the camera follows, in `den_camera.gd`.

**Changing the art** (`pip install numpy scipy scikit-image fast-simplification opencv-python-headless pillow`), about 20 seconds in all:

    cd art-source
    python3 rig_export.py /tmp/dragons      # parts.py holds the shapes; same shapes as the generator
    python3 world_export.py /tmp/world      # the den: layout at the top of the file
    python3 icons.py ../assets              # menu pictures (SVG)
    python3 extras.py ../assets             # running sounds
    cd .. && godot --headless --path . --script res://tools/build_meshes.gd -- /tmp/dragons /tmp/world

A new horn, wing or tail in `parts.py` gets its bones by itself. New patterns also need a few lines in `shaders/dragon.gdshader`.

**Test:** `godot --path . --script res://tests/play_test.gd -- care` (or `run`, `bodies`, `build`; add `--shots=DIR`).

**iPhone:** open in Godot 4.6.1, Project > Export > iOS. It installs beside the other builds.
