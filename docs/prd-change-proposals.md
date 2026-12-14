# Proposed PRD updates

These are proposals only. `PRD.md` remains unchanged until a human approves them.

## ART-01 — Player authoring resolution and world scale

Replace the M2 placeholder-art dimensions with a **40 × 40 art-pixel frame**, **32 art-pixel body height**, and **(20, 40)** bottom-center feet anchor. Set the final default rendered body height to **64 world units** using a derived 2.0× sprite scale. Add comparison presets for 32, 48, 64, and 96 world-unit body heights (1.0×, 1.5×, 2.0×, and 3.0×).

## Section 6.3 — Directions and animation frames

Specify five authored directions (S, SE, E, NE, N) and exact horizontal mirrors for SW, W, and NW. Use four idle frames, six run frames, and six carry frames with the ball held at chest height. Keep the feet row fixed; synchronize run playback to velocity and a body-height-derived stride length. Preserve nearest-neighbor filtering and the data-driven palette swap.

## Constants table — Sprite, height axis, and pitch art

Add these defaults and definitions:

| Constant | Proposed value / definition |
|---|---|
| `PLAYER_BODY_HEIGHT_PX` | `64` world units by default; live comparison presets 32, 48, 64, 96 |
| `SPRITE_ART_BODY_PX` | `32` art pixels |
| `PLAYER_DISPLAY_SCALE` | `PLAYER_BODY_HEIGHT_PX / SPRITE_ART_BODY_PX` |
| `PX_PER_METER_Z` | `PLAYER_BODY_HEIGHT_PX / 1.85` |
| `PITCH_ART_PX` | `3` world units per pitch-art pixel |
| `PLAYER_SPRITE_FRAME_SIZE` | `40 × 40` art pixels |
| `PLAYER_SPRITE_FEET_ANCHOR` | `(20, 40)` frame-local pixels |

These values do not change pitch world dimensions, `PX_PER_METER_X/Y`, the camera zoom, or meter-based game rules.

## M3b — Short arcing kicks at the fixed apex

The 12 m apex makes a 15 m chip read as a tall lob in the M3b desktop capture (`docs/screenshots/m3b/05-chip-fixed-apex-flight.png`). Keep the current fixed-apex rule unless playtesting finds the loft harms readability. If a change is wanted, consider a minimum arc-to-distance ratio or a separate chip-height rule; either would amend KIK-02 and must be approved before implementation.

## FLD-11 / FLD-12 — Pitch markings and goal posts (implemented 2026-12-11 at the human's direction)

The human supplied a pitch guide image and asked for the markings and posts to follow it. Proposed PRD wording:

- **FLD-11** Across the pitch: dead-ball, try and 22 m lines and halfway are solid. The **5 m lines** (x = 5 and 95) are short pieces where they cross the 5 m and 15 m lines and opposite the posts (y = 29–41). The **10 m lines** run touch to touch as dashes, with solid pieces where they cross the 5 m and 15 m lines. Along the pitch: touchlines solid; the **5 m lines from touch** are dashed from the 5 m line to just past the 10 m line, with one piece across halfway; the **15 m lines** are only hash marks (5 m long) across the 5 m, 22 m, 10 m and halfway lines. Dashes: 2 m / 1.5 m gap across the pitch, 1.5 m / 1 m along it (they read about the same size on screen).
- **FLD-12** Each H rises from its two bases on the try line almost straight up the screen (3° lean out over the in-goal); uprights 11 m, crossbar at 3 m, blue padding at the base. The posts' shadow (both uprights and the crossbar) falls across the in-goal at 30°. The original "5 m and 15 m lines run from try line to try line" and 1 m dashes are superseded.
