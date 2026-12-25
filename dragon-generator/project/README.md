# Dragon generator

Makes random dragons in the Pocket Realm look and lets you change every part. Godot 4.6.1, portrait, offline.

- `scripts/dragon_genes.gd`: every gene and its choices, random dragons, the colour rules. A dragon is 12 small numbers and a name, so parents can later pass genes on to babies.
- `scripts/dragon_sprite.gd`, `dragon.gdshader`, `dragon_palette.gd`: draw a dragon from its genes. Use `DragonSprite` anywhere: `sprite.show_dragon(genes)`.
- `scripts/generator.gd`: this screen. `scripts/pixel_ui.gd`: boxes, buttons, text. `scripts/words.gd`: English and German.
- `assets/parts/` holds the parts as data, not colours (explained in `art-source/paint.py`), so any part takes any colour.
- `art-source/` makes the parts (`pip install numpy scipy scikit-image numba opencv-python-headless pillow`, then `python3 export.py ../assets/parts`, about a minute). `stage.py` draws the backdrop.
- Add a part: write its shape in `parts.py`, add its name at the END of the list there and in `dragon_genes.gd`, name it in `words.gd`, run `export.py`. Never reorder a list, or existing dragons change.
- Test: `godot --path . --script res://tests/play_test.gd` (add `-- --shots=DIR` for screenshots).
- iPhone: open the project in Godot 4.6.1, then Project > Export > iOS.

The parts are drawn from the side view of this screen. The den's higher camera needs its own export (EL and YAW in `paint.py`, plus walk and eat poses in `parts.py`).
