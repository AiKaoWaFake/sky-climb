# Customizable sprites (characters, power-ups, backgrounds)

All art lives in `assets/` as PNG files. `tools/png2mem.py` converts it to ROM files in `mem/`, which the renderer loads with `$readmemh`.

| Asset | Size | Files | ROM files |
|---|---|---|---|
| Sprites (items, hazards, event icons) | 16x16, up to 32 | `assets/sprites/NN_name.png` (id = order of NN) | `spr16.mem`, `spr16_pal.mem` |
| Platforms | 64x10, exactly 4 | `assets/platforms/00_normal.png`, `01_moving.png`, `02_breakable.png`, `03_ice.png` | `plat.mem`, `plat_pal.mem` |
| Character | 24x24, 2 frames | `assets/character/frame0.png` (rising), `frame1.png` (falling) | `char.mem`, `char_pal.mem` |
| Background | 32x32 tile per stage | `assets/backgrounds/stage0..4.png` | `bg.mem`, `bg_pal.mem` |

Platform sprites: 00 normal (all stages except Glacier), 01 moving (Clouds), 02 breakable (Clouds), 03 ice (normal platform on Glacier). Transparent pixels (alpha < 128) are not drawn, so rounded ends or holes work. The collision box is always the full 64x10 rectangle.

Sprite ids 19 (`19_hazard_warning.png`, flashing danger sign above falling hazards and in the HUD) and 20 (`20_hazard_shard.png`, falling ice shard, hitbox 12x16) were added.

Sprite ids: 0-8 power-ups (HP potion, heart container, jump boost, spring shoes, jetpack, parachute, shield, star, score x2), 9 UFO, 10 meteor, 11 bird, 12-18 event icons (fog, alien, birds, meteors, quake, reversed, rain). Active power-ups (ids 2-8) are also drawn under the hearts as 16x16 icons; up to 3 event icons show next to the stage name. Keep the file order, only replace the pictures.

## Replace a sprite
1. Edit or replace the PNG (same size, keep the file name). `python tools/make_default_assets.py` restores the defaults.
2. `pip install pillow` once, then run `python tools/png2mem.py` (add `--mif` for Quartus `.mif` files; `.mem` is the same format as `.hex`).
3. In Vivado re-run synthesis (the `.mem` files must be Design Sources; set their type to *Memory File*). For a quick swap without re-synthesis use `updatemem`.

## How the conversion works
- **Transparency:** pixels with alpha < 128 become palette index 0 and are not drawn (sprites and character). Backgrounds are opaque.
- **Palette:** each sprite gets its own 15 colours + transparent (RGB444, 12 bit). Images with more colours are quantized automatically. A 4-bit index per pixel instead of 12-bit colour makes the ROMs 3x smaller: 19 sprites + character + 5 tiles is about 45 Kbit, roughly 2 of the 135 block RAMs.
- **Animation:** the character has a rising and a falling frame (chosen from the physics) and is mirrored in hardware when moving left, so no extra memory is needed. More frames: add them after the existing ones in `char.mem` and extend the address in `renderer.v`.
- **Positioning:** sprites are drawn at the object's pixel position (platforms/items/hazards in world coordinates, event icon at HUD position (300,40)). Backgrounds scroll slowly at half the climb speed (`bg_off`).
- **Memory efficiency / timing:** ROMs are synchronous (block RAM) with the palette lookup in small distributed ROMs; the pipeline reads one sprite per pixel (priority: event icon > hazard > item).
