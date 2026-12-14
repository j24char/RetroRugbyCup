> **2026-12-10:** frames are now **50 × 50** (atlas 2550 × 400, feet anchor (25, 50), feet row 49, hitbox rows 25–42). The 40 × 40 figures below describe the original art, which now sits bottom-centred in the larger frames (offset +5, +10) until it is repainted. See `docs/sprite-painting.md`.

# Player Sprite Specification v2

This specification defines a drop-in replacement for the generated sprite sheet. It covers the M2.1 correction to `ART-01` and Section 6.3, plus the M3b kick animations (`ART-06`); see [the PRD change proposal](./prd-change-proposals.md). Runtime slicing, animation names, and palette swapping must keep working without code changes.

## Canvas, scale, and anchor

- Each frame is **40 × 40 art pixels**. The player body is **32 art pixels high**, from row 8 through row 39; cap/hair may reach row 7. The final default world body height is 64 units at 2.0×; frame padding is included in the rendered sprite.
- The exact feet anchor is the bottom-center boundary **(20, 40)** in frame-local pixel coordinates. Keep the lowest boot pixels on row 39 in every frame. The runtime centers the frame at this anchor and uses it for position, Y-sort, and shadows.
- Keep the body inside x = 7–32. Leave the remaining columns transparent for the ball, stride, and direction-specific limbs. The top padding is rows 0–6; no bottom padding is allowed.
- The five-to-six-head-tall stylized figure has a compact 6–7 px head, readable face hint, neck, torso, shorts, visible thighs and calves, sock bands, and boots. No helmet or shoulder pads.
- Render with nearest-neighbor filtering. Do not antialias, rotate, or resample the source pixels.

## Atlas layout

`godot/assets/sprites/players/player_indexed.png` is a 2550 × 400 sheet:

- 51 columns of 50 × 50 frames; 8 rows in the direction order below.
- Columns 0–3: `idle` (4 frames); columns 4–9: `run` (6 frames); columns 10–15: `carry` (6 frames).
- Columns 16–18: `kick_punt` (3 frames); columns 19–21: `kick_place` (3 frames); columns 22–24: `kick_drop` (3 frames). Each kick animation is non-looping and shares the same contact frame at frame 2.
- M4 (`ART-06`) columns 25–47, in this order: `tackle` 25–27 (3, lunge), `fall_tackled` 28–31 (4), `fall_tackler` 32–35 (4), `grounded_ruck` 36–37 (2, looping roll), `get_up` 38–40 (3), `ruck_bind` 41–42 (2, looping), `fend` 43–44 (2, extended arm), `sidestep` 45–47 (3, lateral lean). Only `grounded_ruck` and `ruck_bind` loop. The runtime also uses `tackle` for the stumble state.
- M5 (`SCR-01`) columns 48–50: `dive` (3 frames, non-looping): the try dive. The carrier leans forward from about 30° to lying flat with the ball held to the ground; the lowest pixel stays on row 39.
- Rows: N, NE, E, SE, S, SW, W, NW. Author N, NE, E, SE, and S. SW mirrors SE, W mirrors E, and NW mirrors NE exactly.
- Carry uses full frames with the ball held at chest height. Keep the ball and holding-arm pixels within the frame:

| Authored view | Ball frame offset (x, y) | Ball size |
|---|---:|---:|
| N, NE, SE, S | (22, 18) | 8 × 6 px |
| E | (24, 18) | 8 × 6 px |
| SW, W, NW | Exact horizontal mirror of SE, E, NE | Mirrored |

No text, jersey numbers, one-sided badges, or details that become incorrect when mirrored. Kit stripes, facial features, hair, and ball seams must all mirror cleanly.

## M4 tackle and breakdown poses

- **Grounded poses** (`fall_*` last frame, `grounded_ruck`) lie horizontally. The **lowest body pixel stays on row 39**, so the feet anchor `(20, 40)` remains the body base for Y-sorting and shadows. Centre the lying body horizontally in the frame.
- `fall_tackled` falls backward (away from the facing direction); `fall_tackler` falls forward onto the carrier. `get_up` reverses the fall in three steps.
- `ruck_bind` is bent over at the hips (about 45–50°), with the head toward the facing direction.
- `fend` extends the leading arm horizontally toward the facing direction. `sidestep` leans laterally with a run-cycle leg pose.
- These poses began as nearest-neighbour rotations of the authored idle/run poses. They are now ordinary paintable frames in `art/players/player_paintable.png` (see `docs/sprite-painting.md`). Repainted poses keep the same columns, frame counts, palette slots and mirror rules.

## Direction and pose guide

- S (row 4) and SE (row 3) show two eyes; E (row 2) shows a profile eye. NE/N are back-facing, with no front-facing eyes. Hair and face details must stay inside the silhouette.
- **The head is a solid rounded rectangle** (rows 7–14, columns 15–24, with the two top corners cut). It has a one-pixel outline and a filled 8 × 6 face, and it must never have a hole. Optional layers (hair styles 2–3, facial hair 1–2) sit strictly inside the face, never overlap each other, and are drawn only in the E/SE/S views. The palette shader renders an unselected optional layer as `skin_base`, never as transparent. `test_ball_spin_and_head_sprites.gd` enforces this.
- The S-facing idle reference has a narrow head, shaded short-sleeve shirt with collar/trim or hoops, arms hanging naturally, shorts, two separated legs, sock bands, and boots. Use distinct silhouette steps rather than a rectangular full-body fill.
- Light comes from the top-left in every direction: left/top planes use the highlight tone, center planes the base, and right/bottom planes the shadow tone. Use a dark colored outline and selective lighter outline pixels; avoid pure black outlines everywhere.

### Run cycle key poses (S-facing)

The six frames form a loop. Arms swing opposite the legs; boots remain on the same baseline:

```text
Frame       1       2       3       4       5       6
Left arm    back    back    neutral forward forward neutral
Right arm   forward forward neutral back    back    neutral
Left leg    forward forward neutral back    back    neutral
Right leg   back    back    neutral forward forward neutral
Body        level   rise    level   settle  level   rise
Feet row      39      39      39      39      39      39
```

Keep idle to four subtle breathing/weight-shift frames with feet fixed. Carry follows the run poses and preserves the ball at the chest in every frame. Punt, place, and drop kicks use a three-frame wind-up/contact/follow-through, with the ball launch synchronized to the contact frame. Runtime stride synchronization changes playback speed; do not bake speed changes into the sprite.

## Indexed palette and shading ramps

The PNG stores palette indices in the alpha byte (index 0 is transparent); RGB is white for every nontransparent pixel. The shader decodes the index and replaces it with per-player/per-team colors. Do not use partial transparency, gradients, or unlisted indices.

The source atlas has these exact indices. The reference hex colors are the default shader-preview colors; runtime materials replace them with each player's derived ramps.

| Index | Material / shade | Reference |
|---:|---|---|
| 0 | Transparent | `#00000000` |
| 1 | Selective outline | `#1A1F29` |
| 2 | Outline highlight | `#59636E` |
| 3 | Hair style 1 shadow | `#0F0D0D` |
| 4 | Hair style 1 base | `#2E1F1A` |
| 5 | Hair style 1 highlight | `#573D2B` |
| 6 | Hair style 2 overlay shadow | `#0F0D0D` |
| 7 | Hair style 2 overlay base | `#2E1F1A` |
| 8 | Hair style 2 overlay highlight | `#573D2B` |
| 9 | Hair style 3 overlay shadow | `#0F0D0D` |
| 10 | Hair style 3 overlay base | `#2E1F1A` |
| 11 | Hair style 3 overlay highlight | `#573D2B` |
| 12 | Facial hair option 1 shadow | `#0F0D0D` |
| 13 | Facial hair option 1 base | `#2E1F1A` |
| 14 | Facial hair option 1 highlight | `#573D2B` |
| 15 | Facial hair option 2 shadow | `#0F0D0D` |
| 16 | Facial hair option 2 base | `#2E1F1A` |
| 17 | Facial hair option 2 highlight | `#573D2B` |
| 18 | Skin shadow | `#7A4D33` |
| 19 | Skin base | `#C2855C` |
| 20 | Skin highlight | `#EDBA8A` |
| 21 | Shirt primary shadow | `#0D1426` |
| 22 | Shirt primary base | `#1F3361` |
| 23 | Shirt primary highlight | `#4F669C` |
| 24 | Shirt trim shadow | `#8C8C8C` |
| 25 | Shirt trim base | `#C7C7BF` |
| 26 | Shirt trim highlight | `#FAF7E0` |
| 27 | Shorts shadow | `#0A0F1C` |
| 28 | Shorts base | `#172135` |
| 29 | Shorts highlight | `#36455E` |
| 30 | Socks shadow | `#8C8C8C` |
| 31 | Socks base | `#DBDBD1` |
| 32 | Boots shadow | `#0A0A0D` |
| 33 | Boots base | `#29241F` |
| 34 | Ball shadow | `#613314` |
| 35 | Ball base | `#B87A33` |
| 36 | Ball highlight | `#F0C26B` |

Hair style 1 is the shared cap; styles 2 and 3 are distinct overlays. Facial-hair option 0 hides facial hair; options 1 and 2 select the two shapes. The runtime data already accepts eight hair-style values and three facial-hair values and maps them onto these authored choices.

The shader derives ramps from base colors: clamp each base channel to 0.05–0.95, multiply by 0.58 for shadow, and blend 24% toward white for highlight. It supplies six skin bases and at least eight hair bases; kit primary, trim/secondary, and shorts are derived from `TeamDefinition`. Socks use a two-tone trim ramp and boots use a two-tone neutral ramp. Maintain a consistent top-left light source.

## Artist brief

Create a readable, shaded 16-bit-style rugby player in a 40 × 40 indexed frame. The body is 32 pixels tall, about five to six heads high, and anchored at bottom-center (20, 40). Draw five unique views (N, NE, E, SE, S) and mirror the other three. Include a small head with hair and face hint, neck, collared/trimmed or hooped shirt, opposite-swinging arms and legs, shorts, visible thighs/calves, sock bands, and boots. Use three-tone ramps for skin, hair, shirt, trim, shorts, and ball; two tones for socks and boots; selective colored outlines; fixed feet rows; and top-left lighting. Make idle (4), run (6), chest-carry (6), punt (3), place (3), and drop (3) frames. No text, numbers, crests, sponsors, helmets, shoulder pads, or asymmetric details. Save exact palette-index codes as specified; preserve the frame and atlas grid so the PNG can replace the procedural sheet directly.

## Painting and importing

The player art is hand-painted. The source of truth is the colour sheet `art/players/player_paintable.png`: 5 painted directions, with the palette slots shown as fixed reference colours. `scripts/tools/import_player_paintable.gd` (or the Sprite Viewer's import button) converts it into the alpha-indexed `player_indexed.png` and mirrors SW/W/NW. The full workflow, layout table and rules are in `docs/sprite-painting.md`.

The procedural generator `generate_player_atlas.gd` is retired. It refuses to run while the painted sheet exists, unless you pass `-- --force`.
