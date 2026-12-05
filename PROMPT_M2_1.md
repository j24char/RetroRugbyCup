# Prompt: Milestone M2.1 (Player Scale and 16-bit Sprite Upgrade)

> Paste everything below the line into your coding agent. This is a **corrective pass on M2** based on user testing. Do it before starting M3.

---

You are continuing work on **Retro Rugby Cup**. Source of truth: `PRD.md`. Working rules: `AGENTS.md`. Re-read PRD Sections 4.6, 6.3, 10, and the **Orientation and coordinates** section of `AGENTS.md`. Review `docs/sprite-spec.md`, `docs/m2-visual-checklist.md`, and `constants.gd` from M2.

## Problem (from user testing)
1. Players are **about 4x too big** on screen (currently 120×180 world units, 12×18 art px displayed at 10x).
2. The art is **too blocky and low-detail to read as people**. The target is a **16-bit look**: smaller, detailed, shaded sprites with readable heads, torsos, arms, legs, shorts, socks, and boots.

## Goal
Shrink players to roughly one quarter of their current on-screen height and replace the placeholder sprites with a **higher-resolution, shaded, 16-bit-style set** that still uses the palette-swap pipeline (kits, skin, hair, facial hair), then re-fit everything that depended on the old size. **No new gameplay.**

This is **desktop-only** (PRD DEV-12/DEV-14). Do **not** run any native or EAS build.

## Design decisions

- **Interpretation of "4x too big":** linear height. New default on-screen player body height `PLAYER_BODY_HEIGHT_PX = 48` world units (was 180; ~3.75x smaller). Total sprite height in the frame includes padding.
- **Authoring resolution:** the player body is **32 art pixels tall** (`SPRITE_ART_BODY_PX = 32`), roughly 14–16 art px wide. Display scale `PLAYER_DISPLAY_SCALE = PLAYER_BODY_HEIGHT_PX / SPRITE_ART_BODY_PX = 1.5`. Frame size **40×40 art px**, feet anchor at the bottom-center of the body (document the exact pixel). This replaces the M2 spec of 12×18 at `ART_PX = 10` for **sprites only**.
- **Size presets for comparison:** display scale presets **1.0 (body 32), 1.5 (48, default), 2.0 (64), 3.0 (96)** so the user can choose after seeing them. Everything derived from player size must follow `PLAYER_BODY_HEIGHT_PX`.
- **Constants (all in `constants.gd`):**
  - `PLAYER_BODY_HEIGHT_PX = 48`, `SPRITE_ART_BODY_PX = 32`, `PLAYER_DISPLAY_SCALE` (derived).
  - `PX_PER_METER_Z = PLAYER_BODY_HEIGHT_PX / 1.85` (height axis: player ≈ 1.85 m). Add it now; M3's ball arcs and the posts' crossbar height will use it.
  - `PITCH_ART_PX = 3` world units for pitch/backdrop detail (was `ART_PX = 10`), so the pitch and players share a similar level of pixel detail. Pitch line thickness ≈ 2 pitch art px; dashed-line meter lengths stay as in the PRD.
  - Hitbox radius, separation distance, ground-shadow size, and user-marker ellipse size derive from `PLAYER_BODY_HEIGHT_PX` (suggested start: hitbox radius ≈ 0.2 × body height; marker ellipse noticeably larger than the shadow, drawn as a ring).
- **Unchanged:** the pitch world size (980 × 2880), px-per-meter on x and y, and the 1920×1080 reference. **Rule distances stay in meters** (tackle, pickup, etc.) via the axis helpers; do not rescale them.
- **Movement speeds stay in px/s.** At 48 px tall, 210 px/s is about 4.4 body lengths per second (the old, bigger sprites looked slow). Do not retune unless the new size looks wrong; report what you see.
- **Camera:** the full pitch width must stay visible (PRD FLD-07), so camera zoom is not a lever. Player size is the only lever. Do not change camera zoom in this task.

## Tasks

Do these in order, one PR (or commit group) per task.

### 1. Constants and scale refactor
- Add and use the constants above. Remove or rename the old sprite-related use of `ART_PX = 10`; keep `PITCH_ART_PX` for the pitch.
- Make `PLAYER_BODY_HEIGHT_PX` the **single source** for sprite display scale, hitbox, shadow, marker, and anything else tied to player size. Changing it (or the preset) must resize everything coherently with no code changes.
- Update constants-guard tests accordingly.

### 2. Sprite spec v2 (`docs/sprite-spec.md`, artist-ready)
Rewrite so a human artist (or an image/pixel-art tool) could produce a drop-in replacement without code changes:
- Frame size, body height, feet anchor pixel, padding rules.
- **Directions:** author **5 unique directions** (S, SE, E, NE, N) and **mirror horizontally** for SW, W, NW. State which details must not be asymmetric (no text, numbers, or one-sided details that break when mirrored).
- **Animations and frame counts:** `idle` (4 frames, subtle breathing/shift), `run` (**6 frames**), `carry` (run frames with the ball held at the chest, as an overlay or as full frames; overlay offsets per direction). No other animations yet.
- **Indexed palette with shading ramps** (one reference color per index): skin (3-tone ramp), hair (3), shirt primary (3), shirt secondary/trim (3), shorts (3), socks (2), boots (2), outline (1), eye (1), facial hair (2). Light source from top-left, consistently.
- **Style guide (the quality bar):** ~5–6 heads tall stylized proportions; clear head with hair and a face hint (eyes at least in S/SE/E views); neck; shirt with collar and secondary-color trim or hoop stripes; **arms swing opposite the legs**; shorts; visible thighs and calves; **sock bands**; boots; **colored selective outlines** (not pure black everywhere); 3-tone shading per material; **no helmet and no shoulder pads**. Include ASCII or described reference for the S-facing idle pose and the run cycle key poses.
- An **"Artist brief"** section summarizing the above on one page.

### 3. Procedural sprite generator v2
Replace the M2 placeholder generator in `tools/` with one that renders **convincing 16-bit-style players** to the spec:
- Compose from body parts (head, hair, torso, arms, shorts, legs, socks, boots) with per-direction part offsets and draw order, per-frame limb positions for the 6-frame run cycle, shaded using the 3-tone ramps, with selective outlining. 5 directions generated, 3 mirrored.
- Generate the **indexed base sheet** (palette index colors), so the same palette-swap shader drives all variation. Deterministic output (no randomness unless seeded).
- Keep generated sheets committed under `godot/assets/sprites/players/` and the generator script re-runnable.
- If the result still reads as blocky "dolls", say so honestly in your report and propose an artist-drawn replacement path (the spec makes it drop-in); do not pretend it is finished art.

### 4. Palette-swap shader v2
- Extend the shader to map **ramps** (3 tones per region) rather than single colors. Per-player uniforms: shirt primary and secondary ramps, shorts ramp, sock/boot colors, **6 skin tones** (3-tone ramps each), **≥ 8 hair colors** (ramps), facial hair color.
- **Ramp derivation:** compute the 3 tones from one base color automatically (darker shadow, lighter highlight) so TeamDef colors and avatar fields still drive everything.
- Avatar layers stay data-driven: **≥ 3 hair styles and ≥ 2 facial-hair options** (structure ready for ≥ 8 and ≥ 3 later). Nearest-neighbor filtering. The kit-contrast swap (ART-04) keeps working.

### 5. Animation and rendering updates
- **Stride-synced run animation:** animation speed = current speed / `STRIDE_LENGTH_PX` so feet do not slide; constant stride length expressed relative to body height. Idle plays when stopped.
- Feet anchor and **Y-sort by feet** unchanged. Add a soft **ground shadow** ellipse under each player (depth cue, PRD 1.1).
- User marker (ellipse/ring at the feet) and the off-screen arrow resized to the new scale; the marker must be clearly distinguishable from the ground shadow.
- Make sure the sprite is rendered with nearest-neighbor at 1.5x without distracting shimmer on desktop at 16:9 and 19.5:9; if uneven pixels are visible, report it with a screenshot and say which preset looks cleanest.

### 6. Re-fit M1 pitch visuals to the new scale
- Redraw grass texture detail, backdrop, line thickness, and goal posts on the `PITCH_ART_PX` grid so they are not chunkier than the players.
- **Goal posts:** keep uprights 5.6 m apart (y), center at y = 35; render crossbar height using `PX_PER_METER_Z` (3 m crossbar) and upright height of about 6–8 m equivalent; keep base/upper layer split for player occlusion.
- Update meter-grid labels and the M1 visual checklist screenshots as needed.

### 7. Dev tools
- **Sprite Viewer** (new entry in `DevMain`): shows all animations in all 8 directions, all 6 skin tones, all hair colors and styles, facial hair options, a sample of national kits (including a contrast-swap pair), at native size and at 4x zoom, with a toggle for the palette-swap debug (shows raw indexed sheet).
- **Size Picker:** a dev control (and number keys) that switches the display preset live (1.0 / 1.5 / 2.0 / 3.0) and resizes everything. Show an on-screen estimate of **physical player height on a typical phone**: assume a landscape screen 390 pt tall (~65 mm) showing 1080 reference units, so `mm ≈ body_height_px / 1080 × 65`. Also show **players as a percent of screen height**. The user will use this to pick the final size.
- Add window-size presets for 19.5:9 and 16:9 if not already present. Players Test and stress mode (30 players) must still work and run at 60 FPS on desktop.

### 8. Tests (GUT, headless)
- **Constants:** `PLAYER_BODY_HEIGHT_PX = 48`, `SPRITE_ART_BODY_PX = 32`, display scale 1.5, `PX_PER_METER_Z` formula; derived hitbox/shadow/marker sizes track `PLAYER_BODY_HEIGHT_PX` when it changes.
- **Sprite sheet validation:** all required animations and directions exist; frame size and anchor match the spec; run has 6 frames, idle 4; **only palette-index colors** appear (no stray colors); mirrored directions are exact horizontal mirrors; in every frame the body height in the S/E idle frame is 32 art px ±1 and the **feet row is consistent across frames** (no vertical jitter); opaque pixel counts are within a sane range.
- **Palette/ramps:** each of the 6 skin tones, ≥ 8 hair colors, and team kit colors produce valid 3-tone ramps (shadow darker than base darker than highlight); kit-contrast swap still works.
- **Animation:** animation speed scales with velocity and stride length; stopped player plays idle.
- **Regression:** all M1 and M2 tests still pass (update fixtures that depended on the old size).

### 9. Documentation
- Update `docs/PROGRESS.md` (what changed and why; new constants; the preset the user should choose from).
- Update `docs/m2-visual-checklist.md` with new screenshots in `docs/screenshots/m2_1/`: Sprite Viewer (all 8 directions, run cycle strip), Players Test at all four size presets (on 16:9), the same at 19.5:9, a close crop of a player at native size and at 4x, a team-vs-team shot, and the goal post/pitch detail.
- **Propose PRD edits** (do not silently change the PRD): ART-01 (sprite size and authoring resolution), Section 6.3 (animation frame counts, 5+mirror), and the constants table (`PLAYER_BODY_HEIGHT_PX`, `SPRITE_ART_BODY_PX`, `PX_PER_METER_Z`, `PITCH_ART_PX`). Put the proposal in `docs/prd-change-proposals.md`.

## Constraints
- Follow `AGENTS.md`: constants file only, typed GDScript, small PRs, requirement IDs in commits.
- **No new gameplay** (no ball physics, passing, tackles, AI, rules). Do not build anything from PRD 7.17 or the Non-Goals.
- Original art only, generated by code or drawn by you. No copyrighted references.
- Players have **no helmets and no shoulder pads**; shirt + shorts + socks + boots.
- **No native build, no EAS build.**

## Exit criteria (all must be true)
- Players are about one quarter of their previous on-screen height (default 48 units) and read clearly as people: head with hair/face hint, torso with shirt trim, swinging arms and legs, shorts, sock bands, boots, shaded and outlined.
- All 8 directions (5 authored + 3 mirrored) work for idle, run, and carry; run animation is stride-synced with no foot sliding.
- Kits, 6 skin tones, hair colors/styles, and facial hair still work via the palette-swap shader, and the kit-contrast swap still works.
- The Size Picker switches among 1.0 / 1.5 / 2.0 / 3.0 live, with physical-size and percent-of-screen readouts, so the user can pick.
- Pitch art, goal posts, markers, shadows, and hitboxes look coherent at the new scale.
- 30 players still run at 60 FPS on desktop; headless GUT (including regressions) passes; CI is green.
- `docs/sprite-spec.md` is artist-ready; screenshots and `docs/prd-change-proposals.md` are in place.

## When you finish, report
1. What you built (by task number).
2. The exact commands to open the Sprite Viewer, Size Picker, and run the tests.
3. Your honest assessment of sprite quality, plus any shimmer or unevenness at 1.5x, and which preset looks best.
4. Final constants and any added.
5. Open questions. **Do not start M3 until I confirm the final size preset.**
