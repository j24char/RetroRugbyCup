# Painting the player sprites by hand

The player art lives in one ordinary colour PNG, **`art/players/player_paintable.png`**. That file is the source of truth: you paint it, then import it into the game.

The game itself uses `godot/assets/sprites/players/player_indexed.png`. That file stores a palette slot in each pixel's alpha channel so the shader can recolour kits, skin and hair. **Never edit it directly**; the importer writes it.

The old procedural generator (`generate_player_atlas.gd`) is retired. It refuses to run while the painted sheet exists.

## Files in `art/players/`

| File | What it is |
|---|---|
| `player_paintable.png` | The art you paint: 2550 × 250 px, transparent background. |
| `player_palette.gpl` | The 36 allowed colours, named by slot. It loads in Aseprite, LibreSprite, GIMP and Krita. |
| `player_paintable_grid.png` | An overlay the same size as the sheet. Use it as a layer above your art and switch it on and off. |
| `player_paintable_guide.png` | A 4× labelled map of every animation, frame, direction and colour. Keep it open beside your editor. |

The overlay shows:

- frame borders in cyan;
- animation boundaries in magenta;
- the feet row in red;
- the shoulder and knee hitbox rows as yellow dots.

## Layout

- **Frames:** each frame is **50 × 50 px** (40 × 40 until 2026-12-10). There are 51 frame columns. The existing art was moved, unchanged, to the bottom centre of each larger frame; repaint it at the higher resolution.
- **Rows, top to bottom:** **N, NE, E, SE, S**.
  - You don't paint SW, W or NW. The importer mirrors them from SE, E and NE.
  - Anything that must not flip, like text or numbers, doesn't belong on the sprite.
- **Columns:**

| Columns | Animation | Frames |
|---|---|---|
| 0–3 | idle | 4 |
| 4–9 | run | 6 |
| 10–15 | carry (ball in arm) | 6 |
| 16–18 | kick_punt | 3 |
| 19–21 | kick_place | 3 |
| 22–24 | kick_drop | 3 |
| 25–27 | tackle | 3 |
| 28–31 | fall_tackled | 4 |
| 32–35 | fall_tackler | 4 |
| 36–37 | grounded_ruck | 2 |
| 38–40 | get_up | 3 |
| 41–42 | ruck_bind | 2 |
| 43–44 | fend | 2 |
| 45–47 | sidestep | 3 |
| 48–50 | dive | 3 |

You paint the tackle, fall, ruck, get-up, fend, sidestep and dive poses like any other frame. They started out as rotated copies of the standing pose, and you can repaint them freely.

## Colours

Paint **only** with the 36 palette colours, and use no anti-aliasing and no soft brushes. Every pixel must be either fully transparent or one exact palette colour. The importer tolerates up to ±6 per channel to absorb colour-profile rounding.

Each colour is a *slot*, not a final colour. The game swaps in each team's kit colours and each player's skin and hair. For example:

- primary blue becomes the team's main shirt colour;
- secondary grey/white becomes its trim;
- skin tones become the player's skin.

Each slot has three shades (shadow, base, highlight); shade with them.

### Hair and facial hair

Hair and facial hair are optional slots:

- **Hair style 1** (brown) is always shown.
- **Hair styles 2 and 3** (purple and teal) only show on players with that style. Other players see **skin** in those pixels.
- **Facial hair 1 and 2** (red and green) work the same way as styles 2 and 3.

So paint optional hair only *inside* the face, over places where skin is acceptable. Don't let different optional styles share a pixel.

## Rules the tests enforce

Run GUT after importing.

- Every frame's lowest painted pixel sits on the **feet row (row 49)**.
- Each frame has between 100 and 700 painted pixels.
- Grounded poses (`fall_tackled`, `fall_tackler` and `grounded_ruck`, checked on frame 2) also reach row 49.
- All 36 colour slots appear somewhere on the sheet.
- The three kick animations must differ from each other.
- The idle body height must match `SPRITE_ART_BODY_PX` in `godot/scripts/config/constants.gd` (±1 px). It is 32 for the current art; when you repaint taller bodies (up to about 45 px), set it to the new height so players keep their on-screen size.
- In the standing poses, the **head is a solid rounded rectangle** (currently rows 17–24, columns 20–29, top corners cut; the test's head box in `test_ball_spin_and_head_sprites.gd` must be updated when the heads are repainted). Optional hair and facial hair stay strictly inside the face.
  - This check is in `test_ball_spin_and_head_sprites.gd`. If you redesign the head, change it there deliberately.
- The painted sheet must match the game atlas, which fails if you forget to import.

The collision box (shoulders to knees) is fixed at rows 25–42 in code (`PLAYER_HITBOX_TOP_ART_ROW` / `PLAYER_HITBOX_BOTTOM_ART_ROW`), whatever you paint.

## Workflow

1. Open `art/players/player_paintable.png` in your editor. Aseprite or LibreSprite is recommended; Photoshop also works with 8-bit RGBA, PNG-24 and no colour profile.
   - Load `player_palette.gpl` as the palette.
   - Optionally add `player_paintable_grid.png` as a top layer.
2. Paint, then save or export the PNG at the same size. Hide or remove the grid layer before exporting.
3. Import. Use any one of these:
   - In Godot, open **Dev menu → Sprite Viewer → "Import painted sheet + reload"**. It imports and redraws every animation in all 8 directions with the live shader.
   - In Godot, use **Dev menu → "Import painted sprites"**.
   - From the command line:
     `godot --headless --path godot -s scripts/tools/import_player_paintable.gd`
4. If any pixel is wrong, nothing is changed. The importer lists each problem with its animation, frame, direction and pixel position. For example: `Colour #FF0000 is not in the palette: tackle frame 1, direction E, pixel (2, 15)`.
5. Run the tests and commit **both** `art/players/player_paintable.png` and `godot/assets/sprites/players/player_indexed.png`.

## Other commands

- **Recreate the sheet from the current game atlas.** This overwrites your painting, so it needs `--force`:
  `godot --headless --path godot -s scripts/tools/export_player_paintable.gd -- --force`
- **Rebuild the grid and guide images.** Only needed if the frame layout changes; requires Python 3 and Pillow:
  `python3 tools/make_player_paint_guide.py`
