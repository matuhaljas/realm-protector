# Pixel art guide: Realm Protector 2

How the game's sprites are made, so new art matches what is already there.
Read this before you draw any new sprite. Keep it up to date when a rule changes.

## 1. Method: sprites are drawn with code

All sprites are made by small Python scripts. There is no hand painting.

- **Library:** `tools/art/pixelart.py` (needs Pillow: `python3 -m pip install pillow`).
  It has the palette, a `Canvas` with shading helpers, `preview()` and `check()`.
- **One script per asset (or per asset family).** Draw shapes with the helpers, then save PNGs.
- **Output to a scratch folder first.** Look at the preview. Copy into `assets/sprites/` only when it looks right.
- **Keep the script in the project:** save it as `tools/art/<asset>.py`, not in a temporary folder.
  The scripts for the art made so far were in temporary folders and are lost (see section 8).

```python
import sys; sys.path.insert(0, "tools/art")
from pixelart import *
c = Canvas(40, 30, seed=1)
c.box(4, 10, 30, 29, ST[2], ST[3], ST[1])    # shaded metal block
c.blob(20, 8, 10, 6, LEAF)                    # foliage clump
c.save("/tmp/scratch/thing.png")
preview(["/tmp/scratch/thing.png", SPRITES + "/player_0.png"], "/tmp/scratch/_check.png")
check("/tmp/scratch/thing.png")
```

**Warning:** `assets/sprites/_generator.py` is the original generator of the first asset set.
It is a good reference for shapes and palette. **Do not run it into `assets/sprites/`.**
It writes every sprite again, with the old dark outline, and removes all later changes.
If you run it, give it a scratch folder.

## 2. Style rules

1. **No outer outline.** Earlier sprites had a 1 px `#16131f` outline. It was removed from all sprites
   (backup: `_backup_outlines/`). Dark pixels *inside* a sprite are fine (windows, seams, gaps).
   `check()` counts outer-outline pixels; the number must be 0.
2. **Light comes from the top-left.** Top and left edges are lighter, bottom and right edges are darker.
   `box()`, `ellipse()`, `blob()` and `cylinder()` do this for you.
3. **Use the palette ramps** in `pixelart.py` (3–5 shades each, dark to light). Use 2–4 shades per material.
   Do not add new colours unless you must. Then put them in `pixelart.py` as a new ramp.
4. **No anti-aliasing, no gradients, no blur.** Every pixel is one solid colour.
   Use dithering or `speckle()` for texture (rust, cracks, stars).
5. **Post-apocalyptic sci-fi mood:** slate metal, rust, scrap, hazard stripes (`hazard()`),
   cyan tech glow (`CY`), purple rift (`PU`). Early or poor things look scrappy (patches, rivets, rust);
   advanced things look clean (glass, cyan light).
6. **Muted backgrounds, strong foreground.** Background art is darker and less saturated, and
   the game adds haze to it. Things the player uses must stand out from the background.

## 3. Sizes and placement

- **Draw at 1×.** Scenes show most sprites at **scale 1.5** (characters, buildings, trees, items).
- **The bottom row of the canvas is the ground line.** Leave no empty rows under the sprite.
  In the scene, set the sprite `position.y = -height / 2` so the bottom touches the ground.
- **Versions of one object have the same canvas size** (wall levels, stand item states,
  marked trees, broken versions). Then they swap in place with no position change.
- Reference sizes (1×):

| thing | size |
|---|---|
| player | 28×36 |
| NPC / small enemy | 14×20 |
| brute enemy | 24×28 |
| coin (world) | 6×6 (4×4 after outline removal) |
| purse coin frames | 9×9, strip of 8 |
| wall wood / lvl 1 / 3 / 4 | 34×40 / 34×40 / 34×56 / 34×64 |
| turret lvl 1 (scrap) / lvl 2 / lvl 3 | 26×44 / 26×58 (`turret.png`) / 26×66 (`turret_lvl2.png`) |
| tree (oak / pine / dead) | 48×60 / 32×70 / 42×54 |
| stand | 40×54 |
| chest (closed / open) | 22×20 |
| town center lvl 1 / 2 | 64×44 / 112×56 |
| dome / dome lvl 2 | 150×68 / 150×80 |
| rubble pieces | 11–16 wide, 4–9 high |
| ground tile | 32×32 |
| background layers | 320 wide (sky 180 high, mountains 90, ruins 80); shown at 1.806× |

## 4. Techniques that worked

- **Shaded shapes:** `box()` for panels and crates, `cylinder()` for trunks, posts and pipes,
  `ellipse()` for round things, `blob()` (noisy shading, ragged edge) for foliage, bushes and heaps.
- **Derived versions:** make variants from the base sprite. Do not draw them again.
  - *Broken:* cut the top away along a jagged line, scorch the pixels under the cut (multiply by 0.5–0.8),
    knock holes, add bent ribs and a rubble heap at the bottom.
  - *Item states (stands):* flood-fill each item from a seed pixel and remove it. Only remove a shared
    edge pixel when the item on the other side is also gone.
  - *Marked tree:* draw a yellow/black tape band around the trunk.
- **Animation frames:** 2 frames is enough for idle, walk and fire flicker. Change only the moving part.
  Use the same random seed for the rest, so nothing else jitters.
- **Tileable strips** (forest backdrop, backgrounds): `Canvas(w, h, wrap=True)`. Draws past the right
  edge wrap to the left. Fill the lower part solid so the background does not show through gaps.
- **Overlap:** for piles (coins in the purse), the sprite can be bigger than its physics shape.
- **Variety:** random seeds for positions and heights, but a fixed seed per asset, so a re-run gives
  the same image.

## 5. Workflow (do every step)

1. Look at 3–4 existing sprites that are near the new thing (`preview()` them at 6–10×).
2. Write the script. Save the output to a scratch folder.
3. `preview()` the new sprite **next to the player and a related sprite**, bottom-aligned, on `sky_day.png`.
   Look at it. Fix what looks wrong (scale, contrast, flat shapes, stray pixels). Repeat.
4. `check()` it: no outer outline, a sane colour count, bottom row used.
5. Copy into `assets/sprites/`. Godot imports it when the editor gets focus.
6. Render it in the game (day **and** night) before you call it done. Night tint and haze change
   how it looks.
7. Save the script as `tools/art/<asset>.py`.

## 6. In-game rendering of art (shaders that change the look)

These are applied at run time. Do not paint them into the PNG.

- **Night:** a `CanvasModulate` tint (`DayNight.night_tint`). Water and HUD layers apply it by hand.
- **Background haze:** mountains 45%, ruins 30% blend toward the sky colour (`DayNight.haze`).
  The forest backdrop uses 35% / 12% plus ground fog.
- **Water:** reflects the screen above the ground, with ripples (`scripts/water.gd`).

## 7. Godot rules for art changes

- **Close the Godot editor before you edit any `.tscn` file.** If a scene is open in the editor while
  the file changes on disk, the editor can save `script = null` or old data over it.
  Editing scripts and PNGs with the editor open is safe.
- New sprite-sheet animations go in the scene's `SpriteFrames` (an `AnimatedSprite2D`).
- Do not use filtering: the project uses nearest-neighbour textures (`default_texture_filter=0`).

## 8. Art made so far, and how

The scripts for these were in temporary folders and are lost. Make them again with `pixelart.py`
if you need changes, and save the new scripts here.

| asset | how it was made |
|---|---|
| `tree_oak/pine/dead(.png, _marked.png)` | trunk with cylinder shading + blob clumps / stacked triangle tiers / recursive branches; tape band for `_marked` |
| `roman/<style>_<glyph>.png` | glyph masks (I V X L C) with stone, gold and holo shading |
| `dome_broken.png` | derived from `dome.png` (cut, scorch, holes, ribs, rubble) |
| `control_center_a_lvl1/2(_broken).png` | boxes, corrugated metal, rust, window, antenna; broken = derived |
| `weapon_stand_0..3`, `tool_stand_0..3` | items flood-filled out of the full stand |
| `purse_back/front.png` | a half-width profile `w(y)` gives the art and the physics walls; inside is opaque dark, edge is soft brown |
| `purse_coins.png` | 8 ellipse coins (gold and silver, face-on, tilted, edge-on) |
| `forest_*.png`, `forest_tall_far/near.png`, `bush_0..2.png` | tileable strips: tree rows, fog fill, undergrowth band |
| `rubble_0..4.png` | plank, barrel, tire, plate, crate; small boxes and lines |
| `item_tool/weapon.png`, `bullet.png` | a few pixels set by hand |
| `vagrant_camp_0/1.png` | tarp lean-to, bedroll, pot, fire (2 flame frames) |
| `wall_wood.png` | **script kept:** `tools/art/wall_wood.py`. Narrow scrap barricade (about 20 px of art on a 34×40 canvas): posts, nailed planks, X brace, rusty patch |
| `chest_closed.png`, `chest_open.png` | **script kept:** `tools/art/chest.py`. Metal supply locker 22×20: hazard stripe, red lock light; open = lid up, cyan light, gold inside |
| `player_low_0/1.png`, `player_lean_low_0/1.png`, `lifegem.png` | **script kept:** `tools/art/player_low_power.py`. Low power = derived from the player frames by colour mapping (crown gem -> gold, platform orange and flame -> rust, cyan nose light -> slate). Lifegem: 5×6 crystal, `GEM` ramp |
| `turret_scrap.png`, `lock.png` | **script kept:** `tools/art/turret_scrap.py`. Turret lvl 1: wooden A-frame scaffold, plank platform, scrap gun box with pipe barrel (faces right). Padlock 7×8 for locked upgrades |
| all outlined sprites | outer outline removed with `strip_outline()` (run once only) |
