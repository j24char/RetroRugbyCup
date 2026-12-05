# Prompt: Milestone M2 (Players and Controls)

> Paste everything below the line into your coding agent **after M1 is complete and you have confirmed it**.

---

You are continuing work on **Retro Rugby Cup**. Source of truth: `PRD.md`. Working rules: `AGENTS.md`. Re-read PRD Sections 4.6, 6, 7.6, 8, 9 (AI-05 only), 10, and 15 (M2), plus the **Orientation and coordinates** section of `AGENTS.md`. Check `docs/PROGRESS.md` and the M0/M1 ADRs and checklists for the current state.

## Goal

Complete **Milestone M2 (Players and Controls)**: both teams (15 players each) on the pitch as retro pixel-art players with 8-direction movement, driven by the seven attributes (Speed, Agility, Strength, Tackling, Passing, Kicking, Stamina), controlled by the user through an on-screen joystick and buttons, with the user marker and off-screen arrow. **No ball physics, tackles, passing, kicking, AI, or rules yet.**

This milestone is **desktop-only** (PRD DEV-12/DEV-14). Do **not** run any native or EAS build. If you think one is needed, stop and ask.

## Design decisions to follow

- **Sprites:** authored at **12×18 art pixels**, displayed at `ART_PX = 10` (120×180 world units). World positions are **not** snapped to the art grid. Sprite origin/anchor is at the **feet** (so Y-sorting uses the feet).
- **Positions and movement are in px (isotropic on screen)**, per PRD FLD-04. Speeds are in **px/s**; rule distances use the meter helpers (`m_to_px_x`, `m_to_px_y`, `m_to_px_dir`). Consequence to document in `docs/PROGRESS.md`: at 24 px/m along x and 14 px/m across y, the same px/s means different m/s on each axis. That is intended.
- **Starting values** (all in `constants.gd`, all tunable; report how they feel):
  - `max_speed_px_s = 160 + 1.0 × speed` (Speed 100 ≈ 260 px/s ≈ 10.8 m/s along x; Speed 50 ≈ 210 px/s).
  - Acceleration and turn rate scale with **Agility** (higher Agility reaches top speed sooner and turns tighter; sharp cuts lose speed unless Agility is high).
  - Joystick magnitude scales speed from walk to full sprint; sprinting (above `SPRINT_THRESHOLD` of max speed) drains stamina.
  - Stamina: starts at `100 − fatigue`; drain while sprinting, slow recovery otherwise; effective Speed/Agility/Strength are multiplied by `STAMINA_PENALTY(stamina)`: **1.0 above 60, linearly down to 0.7 at 0** (PRD ATT-02).

## Tasks

Do these in order, one PR (or commit group) per task, referencing requirement IDs.

### 1. Data and attribute generation
- Parse `TeamDef` / `PlayerDef` (PRD 4.5) from `sample_match_config.json` into typed GDScript classes (generated or validated from the M0 bridge types). Include the avatar fields (`skinTone`, `hairStyle`, `hairColor`, `facialHair`), `fatigue`, and `injuredMatchesRemaining`.
- Implement `attribute_generator.gd` (PRD PLY-05 / ATT-01): deterministic attributes from a nation `rating` (1–100), position bias, and seeded per-player variance (±8). Use it to produce two sample teams of clearly different strength (e.g., rating 85 vs 55) so you can see attribute effects. Position bias: props/locks/flankers/8 favor Strength and Tackling; 9/10 favor Passing; 10/15 favor Kicking; wingers favor Speed; centers favor Strength, Tackling, and Agility.
- Squad = 15 starters (index = position − 1) + 8 reserves. Forwards are 1–8, backs 9–15.

### 2. Player entity
Create `RugbyPlayer` (`CharacterBody2D`) with:
- Attributes, position number (1–15), team side, and state (idle, running, carrying placeholder). Keep movement/stamina math in a pure, testable class (`movement_model.gd`) with no scene dependencies, called from the body.
- **Fixed-timestep movement** (`_physics_process` at 60 Hz) for determinism (NFR-03): desired velocity from input → steered with acceleration and turn limits (Agility) → clamped to the stamina-adjusted max speed.
- **8-direction facing:** quantize the movement direction to N, NE, E, SE, S, SW, W, NW with hysteresis so facing doesn't flicker at boundaries. Idle players face their team's `attackDir`.
- A ground **hitbox** (circle/capsule at the feet; radius in constants) and gentle **separation steering** so players don't stack on each other. No tackles or collisions with consequences yet.
- Y-sorted under `YSortEntities` (sorted by feet).

### 3. Sprites and palette swap (original, procedural placeholders)
- Write `docs/sprite-spec.md`: frame size 12×18 art px, feet anchor, 8 directions in a fixed order, frame counts (idle 2, run 4 per direction), the **indexed palette** (one distinct reference color per region: shirt primary, shirt secondary/trim, shorts, socks, boots, skin, hair, facial hair, outline), and the layer order. Note: **no helmet, no shoulder pads, shirt + shorts** (PRD ART-02).
- Generate placeholder sprite sheets **by code** (a `tools/` script) in that indexed format so a real artist can drop in replacements later without code changes. Provide `idle_*` and `run_*` for all 8 directions, plus a `carry` overlay (ball held at the chest, offset per direction). Do not make other animations yet.
- **Palette-swap shader:** one base sheet; indexed colors are replaced from per-player uniforms (shirt primary/secondary, shorts, skin tone from 6 options, hair color from ≥ 8, facial hair). Avatar layers are data-driven: implement **at least 3 hair styles and 2 facial-hair options** now, with the structure ready for ≥ 8 hair styles and ≥ 3 facial-hair options (the rest are M10 polish). Nearest-neighbor filtering everywhere.
- **Kit contrast (ART-04):** implement `kit_contrast.gd` computing a contrast ratio between the home and away primary colors; if below 3:1, the away team swaps to its alternate (secondary as primary).
- Run-cycle speed scales with the player's current velocity (PRD 6.3, ART-06).

### 4. Teams and a static dev layout
- `Team` node spawns the 15 starters from a `TeamDef` (reserves stay in data). Both teams spawn from `match.start` received through the M0 `LocalTransport` / Mock App panel.
- Create the **formation file format** now (it is reused in M5): `godot/data/formations/*.json` mapping position number → offset in **meters** relative to an anchor, defined for a team attacking right (`+x`); the loader mirrors it for `attackDir = −1` and **clamps to the pitch** (PRD FRM-06). Add `dev_static.json`, a simple spread-out layout for each team in its own half, and a loader with tests.
- Teams attack opposite ways (user team right in the first half). Idle players face `attackDir`.

### 5. Input and controls (PRD INP-01 to INP-06, 7.6)
- **`InputSource` abstraction:** live input (keyboard, gamepad, touch) and **replay** input both produce the same command stream (joystick vector, button press/release events with timestamps in fixed-timestep ticks). All player control reads from it.
- **Virtual joystick** (left-bottom; mirrored when `leftHanded`): works with touch and **mouse-emulated touch** on desktop; radius and dead zone (`JOY_DEADZONE = 0.2`) in constants. Joystick magnitude controls walk-to-sprint speed.
- **Buttons** (right side, diameter ≥ 160 reference units, honoring `controlsScale`): **A PASS**, **B KICK**, **C contextual** (label shows "—" for now), **D EVADE/SWITCH**. In M2 they only emit input events and show pressed/disabled states, except **SWITCH**, which is functional (below). A dev toggle flips D's label between `EVADE` (attacking) and `SWITCH` (defending).
- **Keyboard fallback** per INP-04 (WASD/arrows + `J` `K` `L` `Space`) and gamepad.
- **Control switching:** the user controls exactly one player at a time (CTL-01). `SWITCH` moves control to the teammate **nearest the ball** (use a static placeholder ball at the center spot as the reference point; a dev key moves it). Add a dev key to cycle control manually through all 15.
- Handle `settings.update` (`leftHanded`, `controlsScale`) live via the Mock App panel.
- Input replay: the dev build records the live command stream and seed to `user://replays/*.json` and replays it deterministically (PRD DEV-08).

### 6. User marker and off-screen arrow (PRD MKR-01/02)
- **Elliptical marker centered on the controlled player's feet**, drawn on the ground layer in the team's secondary color (art-pixel chunky, slightly animated pulse is fine).
- When the controlled player is **off-screen**, draw an **arrow at the screen edge nearest the player** (left or right), at the player's y-position on screen, pointing toward the player, with the distance in meters. Put the position/edge math in a pure function with tests.
- Camera: reuse the M1 camera; add a dev toggle for the camera target (**controlled player** or **ball placeholder**) so you can test the arrow by running away from a ball-following camera.

### 7. Dev tools and a stress test
In the desktop harness:
- Add **Players Test** to `DevMain`: both teams on the pitch, controlled player with marker, joystick and buttons visible, window-size presets.
- Dev overlay additions: position number and name above each player, attribute readout for the controlled player (Speed, Agility, Strength, Tackling, Passing, Kicking, Stamina and current stamina), hitboxes, current velocity and facing, FPS and per-frame update time.
- **Stress mode:** all 30 players move around randomly (seeded) to test cost; display average and worst update time. Target: 60 FPS on desktop with 30 active players; log the update cost per frame.

### 8. Tests (GUT; run headlessly)
Write and pass tests for:
- **Movement model:** higher Speed gives a higher top speed (monotonic); higher Agility reaches top speed sooner and turns faster; a 90° cut is slower for low Agility; speed never exceeds the stamina-adjusted max.
- **Stamina:** starts at `100 − fatigue`; sprinting drains it; resting recovers it; `STAMINA_PENALTY` is exactly 1.0 at ≥ 60, 0.7 at 0, linear between.
- **Facing:** 8-direction quantization at the angle boundaries, hysteresis (no flicker), idle players face `attackDir`.
- **Attribute generation:** deterministic for a given seed; variance within ±8; position biases hold on average; a higher-rated team's mean attributes exceed a lower-rated team's.
- **Squad build:** exactly 15 starters one per position 1–15, 8 reserves, forwards 1–8 / backs 9–15, and `index = position − 1`.
- **Formation loader:** mirroring for `attackDir = −1`, clamping to the pitch, all 15 positions present.
- **Kit contrast:** ratio math; swap happens below 3:1 and not at or above it.
- **Joystick:** dead zone, normalization, magnitude-to-speed mapping, left-handed mirroring.
- **Off-screen arrow:** correct edge and y-position for players left of, right of, and above/below the view; hidden when on screen.
- **Determinism:** replaying the same recorded input with the same seed twice yields identical final positions for all 30 players.
- **Control switching:** `SWITCH` selects the nearest teammate to the ball; exactly one controlled player at all times.

### 9. Documentation
- Update `docs/PROGRESS.md` (M2 requirement IDs covered; the px/s vs m/s note; constants added).
- Add `docs/m2-visual-checklist.md` with desktop screenshots in `docs/screenshots/m2/` (both teams on the pitch, run cycle in all 8 directions, palette-swapped kits incl. a contrast swap, each skin tone, marker, off-screen arrow, left-handed layout, 19.5:9 and 16:9).

## Constraints
- Follow `AGENTS.md`: constants file only (no inline tunables), typed GDScript, seeded RNG only, small PRs, requirement IDs in commits.
- **No ball physics, passing, kicking, tackles, breakdown, AI behavior, or rules.** Do not build anything from PRD 7.17 or the Non-Goals. Placeholder static ball only.
- Original art only (procedural placeholders). No real player names; use fictional names.
- **No native build, no EAS build.** All verification is desktop standalone plus headless GUT.
- Players have **no helmets and no shoulder pads**.

## Exit criteria (all must be true)
- `godot --path godot` → **Players Test** shows both 15-player teams on the horizontal pitch in distinct kits (contrast swap works), with no helmets, correct team colors, and visible avatar variety (skin tone, hair, hair color, facial hair).
- The user runs the controlled player with joystick (mouse-emulated touch), keyboard, or gamepad; 8-direction animation looks correct; `SWITCH` and manual cycling work; marker and off-screen arrow behave as specified; left-handed and `controlsScale` settings apply live.
- Attribute differences are visible: a high-Speed, high-Agility player clearly outperforms a low one; stamina drains and slows a sprinting player.
- 30 players active run at 60 FPS on desktop in stress mode; per-frame cost is logged.
- Replay of a recorded input stream reproduces identical results.
- Headless GUT passes all tests in Task 8; CI is green.
- `docs/m2-visual-checklist.md` and `docs/PROGRESS.md` are complete.

## When you finish, report
1. What you built (by task number) and requirement IDs covered.
2. The exact commands to run Players Test, stress mode, and the tests.
3. Final constants (speed formula, accel/turn values, stamina rates, hitbox radius, joystick/button sizes) and how the movement feels. Say what you would tune.
4. Frame-cost measurements for 30 players.
5. Open questions or PRD ambiguities. **Do not start M3 until I confirm.**
