# Prompt: Milestone M1 (Pitch and Camera)

> Paste everything below the line into your coding agent **after M0 is complete and you have confirmed it**. `PRD.md`, `AGENTS.md`, and the M0 outputs must already be in the repo.

---

You are continuing work on **Retro Rugby Cup**. Source of truth: `PRD.md`. Working rules: `AGENTS.md`. Re-read PRD Sections 4.6, 5, 10, and 15 (M1) and the **Orientation and coordinates** section of `AGENTS.md` before writing code. Check `docs/PROGRESS.md` and the M0 ADR for the current state.

## Goal

Complete **Milestone M1 (Pitch and Camera)**: a horizontal rugby pitch built to the PRD's spec, rendered in the Retro Bowl-inspired pixel style, with a smooth look-ahead camera, all driven by constants and verified with automated tests. **No players, ball physics, or rules yet.**

This milestone is **desktop-only** (PRD DEV-12/DEV-14). Do **not** run any native or EAS build. If you think one is needed, stop and ask.

## Design values (authoritative for this milestone)

Retro Bowl cannot be measured, so these design values replace the PRD's "3x Retro Bowl" derivation. Verify that `godot/scripts/config/constants.gd` contains exactly these; if M0 recorded different numbers, **stop and ask** before changing anything.

| Constant | Value |
|---|---|
| Godot reference size | 1920×1080, stretch `canvas_items`, aspect keep-height, nearest-neighbor textures |
| `ART_PX` | 10 world units per art pixel (sprites are authored low-res and drawn at 10x; world positions are NOT snapped to the art grid) |
| `FIELD_WIDTH_PX` (touch to touch) | 980 |
| `FIELD_LENGTH_PX` (dead-ball line to dead-ball line, including in-goal) | 2880 |
| `PX_PER_METER_X` | 24 (= 2880 / 120) |
| `PX_PER_METER_Y` | 14 (= 980 / 70) |

Pitch meters (PRD FLD-05): x ∈ [−10, 110] (left try line at 0, right try line at 100); y ∈ [0, 70] (top touchline y = 0, bottom y = 70). The scale is non-uniform; always use `m_to_px_x`, `m_to_px_y`, `m_to_px_dir`.

## Tasks

Do these in order, one PR (or commit group) per task, referencing requirement IDs.

### 1. PitchModel (pure data, no rendering)
Create `godot/scripts/match/pitch_model.gd` (no scene or node dependencies) that, from the constants, produces:
- The list of **markings** with orientation, style (solid or dashed), and endpoints in meters and px, exactly per PRD 5.2:
  - **Solid:** touchlines (y = 0, 70), try lines (x = 0, 100), dead-ball lines (x = −10, 110), halfway (x = 50), 22 m lines (x = 22, 78).
  - **Dashed:** 10 m lines (x = 40, 60, full width), 5 m lines (y = 5, 65) and 15 m lines (y = 15, 55) running x = 0 to 100.
- Dash geometry (`DASH_LENGTH_M`, `DASH_GAP_M`, FLD-11) as a function returning the dash segments for a line.
- Goal post geometry (FLD-12): centered at y = 35, uprights at y = 32.2 and 37.8, crossbar height 3 m, one set per try line.
- **Zone helpers:** `zone_at(pos)` returning `IN_GOAL_LEFT`, `IN_GOAL_RIGHT`, `PLAY_AREA`, or `TOUCH`; `is_in_touch(pos)`; `clamp_to_pitch(pos, margin_m)`.
- Helper functions: meters ↔ px conversion round-trips, `try_line_x(side)`, and `own_try_line_x(attack_dir)` / `opp_try_line_x(attack_dir)`.

### 2. Pitch renderer
Create the pitch scene (`PitchLayer`) that draws **only from `PitchModel`** (no hand-placed coordinates):
- Alternating mowed grass stripes, vertical, in 10 m bands, two greens (PRD FLD-13). Choose an **original palette visibly distinct from Retro Bowl**; put palette values in one theme resource.
- Markings in an off-white line layer above grass and below entities (FLD-14), solid vs. dashed as specified. Line thickness is a constant (in art pixels, so it looks chunky and retro).
- **No American football markings** (no yard stripes, hash marks, numbers, or end-zone paint) (FLD-10).
- In-goal areas visibly distinct (slightly different grass tone), with the try line, dead-ball line, and touchlines clear.
- A simple pixel-art **backdrop** above and below the pitch (stands/ads placeholders with no real branding) that never hides play (FLD-13).
- Goal posts as an H-shape with base and upper sections as **separate sprites/draw layers** so players can render between them (PRD CAM-03).
- Everything drawn at the `ART_PX` grid (crisp, nearest-neighbor), using colored shapes or simple pixel sprites generated in code. No external assets needed.

### 3. Render layers (PRD CAM-03)
Set up `MatchScene`'s draw order exactly as the PRD lists, with empty placeholder nodes where later milestones plug in: backdrop → grass → markings → ruck offside overlay (empty) → goal post base → shadows (empty) → entities (Y-sorted, empty) → goal post upper → user marker/arrow (empty) → kick overlay (empty) → HUD. Document the layer order and z-indices in a comment block and in `docs/PROGRESS.md`.

### 4. Camera
Implement `Camera2D` per PRD CAM-01/02 and Section 5.1:
- **Fixed vertical position** centered on the pitch (y = 35 m); the camera scrolls **horizontally only**. The full pitch width must be visible at the reference size (980 px of 1080 leaves a small backdrop margin).
- Smooth follow (lerp, `CAM_LERP` constant) of a **target** with a **look-ahead bias in the direction of play**: offset along `attackDir` by `CAM_LOOKAHEAD_PX` (constant). The look-ahead must flip correctly when `attackDir` changes (teams switch ends at half-time).
- Clamp the camera so it never shows beyond the backdrop edges at the dead-ball lines.
- A `set_kick_zoom(active)` hook that eases the camera out slightly for kicks (CAM-02); expose the zoom level as a constant. It need not be used yet.
- Check wider and narrower aspect ratios (keep-height means a wider screen shows more length): 19.5:9, 20:9, 16:9, and 4:3. The full width of the pitch must stay visible in all of them.

### 5. Dev tools for this milestone (PRD DEV-03/04)
In the desktop dev harness from M0:
- Add a **Pitch Test** entry to `DevMain` that loads the pitch and a placeholder **target** (a colored circle) the user moves with keyboard/WASD, arrows, or the mouse. The camera follows it.
- Dev overlay layers (`F1` toggles the overlay; `F2` toggles the **meter grid**):
  - **Meter grid:** lines every 5 m along x and y with labels at every 10 m (so non-uniform scaling is visible), plus a coordinate readout of the target in px and meters.
  - Toggle for `attackDir` (press a key to flip left/right) to verify the look-ahead flip and the `own/opp_try_line_x` helpers.
  - Window-size presets for 19.5:9 and 16:9 (and 4:3) from the dev menu.
- Show the current zone (`IN_GOAL_LEFT`, `PLAY_AREA`, `TOUCH`, ...) next to the target.

### 6. Tests (GUT; run headlessly)
Write and pass tests for:
- **Marking positions:** every marking's px position computed from constants (e.g., halfway x = 50 × `PX_PER_METER_X` from the left dead-ball edge; 22 m lines at 22 and 78 m; 10 m lines at 40 and 60 m; 5/15 m lines at y = 5/15/55/65).
- **Solid vs. dashed:** assert the style of each marking per PRD 5.2 (e.g., the 10 m lines and 5/15 m lines are dashed; touch, try, dead-ball, halfway, 22 m are solid). Assert no marking outside the spec list exists.
- **Dash geometry:** dash count and gap sizes match `DASH_LENGTH_M`/`DASH_GAP_M`.
- **Posts:** y = 35 center, upright spacing 5.6 m, crossbar 3 m, one per try line.
- **Zones and touch:** `zone_at` and `is_in_touch` at boundary points (on the touchline counts as touch; on the try line counts as in-goal side per PRD SCR-01; just inside/outside each boundary).
- **Conversion helpers:** meter↔px round trips for both axes and for arbitrary directions.
- **Camera:** look-ahead sign flips with `attackDir`; camera clamp at both ends; full pitch width visible at the aspect-ratio presets.
- **Constants guard:** a test that fails if `FIELD_WIDTH_PX`, `FIELD_LENGTH_PX`, or the px-per-meter constants drift from the table above.

### 7. Visual verification checklist
Add `docs/m1-visual-checklist.md` with a checklist keyed to PRD FLD-01 to FLD-14 and CAM-01 to CAM-03, and tick it off yourself with desktop screenshots saved to `docs/screenshots/m1/` (full pitch at 16:9, left in-goal, right in-goal, halfway, touchline close-up, dashed lines close-up, goal post).

## Constraints
- Follow `AGENTS.md`: constants file only (no inline numbers), typed GDScript, small PRs, requirement IDs in commits.
- **No players, ball, AI, or rules.** Do not build anything from PRD 7.17 or the Non-Goals.
- Original art only; generate placeholders in code. No real branding on backdrop signage.
- **No native build, no EAS build.** All verification is desktop standalone plus headless GUT.
- The pitch must be defined by **data** (`PitchModel`) and drawn from it, so tests, formations, and later systems share one source of truth.

## Exit criteria (all must be true)
- `godot --path godot` opens the dev menu; **Pitch Test** shows the full horizontal pitch with correct rugby markings (solid and dashed as specified), goal posts, in-goal areas, grass stripes, and backdrop.
- The camera follows the placeholder target smoothly with the look-ahead flipping when `attackDir` flips, clamps at the ends, and the full pitch width is visible at 19.5:9, 20:9, 16:9, and 4:3.
- The meter grid overlay (`F2`) shows 5 m / 10 m spacing and confirms the non-uniform scale (24 px/m along x, 14 px/m across).
- Headless GUT passes all tests in Task 6, and CI is green.
- `docs/m1-visual-checklist.md` is complete with screenshots; `docs/PROGRESS.md` is updated (M1 requirement IDs covered, layer order documented).

## When you finish, report
1. What you built (by task number) and requirement IDs covered.
2. The exact commands to run the Pitch Test and the tests.
3. Final values of the constants used, and any you had to add (e.g., `CAM_LERP`, `CAM_LOOKAHEAD_PX`, line thickness).
4. Visual issues or judgment calls (grass colors, backdrop, post proportions) I should review in the screenshots.
5. Open questions or PRD ambiguities. **Do not start M2 until I confirm.**
