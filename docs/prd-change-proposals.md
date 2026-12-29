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

## INP-02 follow-ups — two contextual buttons (implemented 2026-12-15; **approved and applied to PRD.md 2026-12-16**)

The human revised INP-02/INP-04/INP-05 (two contextual buttons, screen taps for rucks and scrums). Other sections still describe the old four buttons. Proposed wording, matching what was built:

- **INP-03** Contextual rules: carrying = `PASS` (A) / `KICK` (B); defending = `SWITCH` (A) / `DIVE` (B); catch inside own 22 = `MARK` (A); the 9 at the ball = `PICK UP` (B); user lineout = A throws in; placed kicks = B locks the meter. A screen tap adds a player to a ruck or pushes in a scrum (INP-04).
- **TKL-01** The user tackles with `DIVE` (B): a carrier within 2.5 m is tackled (a press slightly out of range is buffered 0.3 s); otherwise the player dives the way he is running (0.4 s) and gets up like a missed tackler. User defenders still auto-tackle at very short range.
- **TKL-03** Evading is removed (human decision): carriers no longer sidestep or fend.
- **TKL-10/11** The user's tackler always rolls away automatically; there is no `ROLL AWAY` input, and `assistedRollAway` no longer has an effect.
- **REC-01** `PICK UP` is the B button.
- **PEN-03** `MARK` is the A button during its 1 s window.
- **SCR-03 / Q26** Drop goal: inside 45 m a quick double-tap of B (second tap within 0.3 s; first held at most 0.2 s) drops for goal; a single short tap still kicks, 0.3 s later.
- **SCM-02/03** Scrums involving the user's team take taps during the 3 s bind: `lead = clamp((userTaps − cpuTaps) / 8, −1, 1)`, where the CPU pushes at 3 / 4 / 5 taps a second (easy / normal / hard); the user's chance of winning the ball moves by `lead × 0.3`, kept within 0.2–0.98. CPU-vs-CPU scrums keep SCM-03 unchanged.
- **INP-04 (rucks)** Each tap commits one more of the user's players to the ruck; he runs in from behind his ruck line and binds on arrival.
- **11.5 HUD** "Right-bottom: buttons A and B (INP-02)".

## KIK-41 — Dropped catches (implemented 2026-12-15; **approved and applied to PRD.md 2026-12-16**)

Proposed wording: only a catch of a kick **in the air** can be dropped. A ball that has landed is gathered cleanly by the first player to reach it (never a knock-on). Catch chance on the full: `clamp(0.85 + 0.0025 × skill − 0.05 × height, 0.60, 0.98)`. A dropped catch spills in any direction and is a knock-on only if it goes forward (INF-04), so about 1–9% of catches end in a knock-on.

## REC-01 / INP-02 / INP-03 — PICK UP moves to A (implemented 2026-12-16, human request after Android playtest)

Playtesting found that a late B press for PICK UP could kick the ball away once the 9 already had it. The human chose to move PICK UP to A with no lockout: a late press now passes the ball away from the ruck instead. Proposed wording:

- **INP-02** A: offense = `PASS`, defense = `SWITCH`, receiving kick = `MARK`, ruck = `PICK UP` (scrum-half at the ball). B: offense = `KICK`, defense = `DIVE`.
- **INP-03** ... the 9 at the ball = `PICK UP` (A) ...
- **REC-01** `PICK UP` is the A button.

## FLD-07 / CAM-02 — Closer camera on phones and tablets (implemented 2026-12-22, human decision after iPhone playtest)

On a phone the full-width camera made players tiny, and kicks zoomed out to the whole pitch length. Proposed wording:

- **FLD-07** On desktop the full pitch width (vertical) is always visible and the camera scrolls horizontally. On phones and tablets the camera is closer (`CAM_HANDHELD_ZOOM = 1.6`) and also follows the ball up and down, stopping `CAM_HANDHELD_TOUCH_MARGIN_M = 4` past each touchline.
- **CAM-02** During kicks the camera pulls out slightly to show the landing area: on phones and tablets to `CAM_HANDHELD_KICK_ZOOM = 1.25`. (Desktop keeps the current pull-out to the full pitch length.)

## REC-01 — PICK UP flashes (implemented 2026-12-22, human request)

Proposed addition: while `PICK UP` is available, the A button flashes (`PICK_UP_FLASH_HZ = 3`) until the ball is picked up.

## ART-02 / FRM-03 — Shorts colour and the lineout lines (implemented 2026-12-29, human request after playtest)

- **ART-02** Proposed addition: the shirt is the national primary colour and the **shorts are the secondary colour** (socks also secondary). When the away kit is swapped for contrast, the colours swap too.
- **FRM-03** Proposed wording for the lines: each team's line is 1 / 4 / 3 / 5 / 7 / 6, one player every 2 m from 5 m to 15 m from touch, facing the other line. Each line stands 1 m back from the mark, so the lines are **2 m apart** (was "~1 m"; at 1 m the two teams' sprites overlapped). Jumpers 4 / 5 / 6 stand at 7 / 11 / 15 m (TCH-04 front / middle / back). Players on the line are not pushed off their marks by teammates.

## Stadium crowd (implemented 2026-12-29, human request after playtest)

Proposed new requirement (art / field section): the stands around the pitch hold a pixel crowd that bobs (3 frames cycled at 5 fps). Fans wear the two teams' colours (mostly the shirt colour, a quarter the second colour) plus about 12% neutral fans. The rest of the seats are split home : away as `1.6 × homeStrength²` : `awayStrength²`, with the away share kept between 12% and 45%. So the home side always dominates, more so when it is good, and a good away team still has a visible following. Strength is the mean of the starters' attributes. The advertising boards sit 2.5 m beyond each touchline and the crowd starts 3.5 m beyond, so on phones (CAM-02 proposal above) the handheld camera's touch margin is now 7 m and shows the front rows.

