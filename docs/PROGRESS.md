# Milestone Progress

## M3b — Kicking (locally complete; awaiting human review before M4)

- [x] `KickModel`, typed kick context/type/result, seeded accuracy, distance and charge formulas, goal geometry, conversion spots, penalty range checks, kickoff minimum, and result signals are implemented and covered by unit tests.
- [x] Mode A placed-kick meter and aiming, Mode B hold-to-charge with live kick type, kick animations/contact timing, `interrupt_kick()`, AI-facing `request_kick()`, fixed-apex `BallFlight`, low-hop grubbers, drop-goal bounce gate, and trajectory preview are integrated into the match engine.
- [x] Goal-plane checks cover the attacking try line, strict upright/crossbar bounds, wrong-post kicks, and bounced drop goals. Results remain signals; no scoring, restart, referee, tackle, or real AI rules were added.
- [x] Catching, seeded contests, spills, catch-on-full detection, kick-camera tracking/return, temporary `DevChaseBehavior`, Kick Test, Kicking Scenarios, and dev diagnostics are implemented.
- [x] Generated `kick_punt`, `kick_place`, and `kick_drop` animations have three frames for all eight directions; the Sprite Viewer displays all three animations and generated mirrors.
- [x] Twenty JSON kicking fixtures are runnable through Kicking Scenarios and the GUT scenario integration tests.
- [x] Desktop screenshots and the animation preview are captured and inspected; see `docs/m3b-visual-checklist.md`.
- [x] Final local regression on Godot 4.7.2 / GUT 9.7.1: 83 tests and 431,866 assertions pass; the pre-existing float/int fixture warning remains. No native/EAS build was run. Hosted CI is unavailable because this workspace is not a Git checkout.
- Requirement coverage: `KIK-01`–`KIK-05`, `KIK-10`, `KIK-20`–`KIK-23`, `KIK-30`–`KIK-32`, `KIK-40`–`KIK-41`, `KO-03`–`KO-04`, `SCR-02`–`SCR-03`, `PEN-01` (range helper only), `CAM-02`, `DEV-04/05/12/14`, and `ART-06`.
- Main tuning: placed meter period 1.2 s; sweet spot 0.85; open-play charge reaches 100% in 1.2 s, holds at 100% until the 1.8 s cycle boundary, then wraps to 0%; charge thresholds are `<0.25` grubber, `0.25–<0.60` chip, and `≥0.60` touch-finder. Range is `25 + 0.45×kicking` m (70 m at kicking 100; 47.5 m at 50). Arcs use the fixed 12 m apex and 24 m/s; grubbers travel at 16 m/s, hop three times from 0.24 m with 0.55 height decay, then roll with 80 px/s² friction.
- Accuracy is `(|power−0.85|×12° + clamp(distance/range,0,1)×6°) × (1.5−kicking/100) × difficulty`; difficulty multipliers are 0.75/1.0/1.35 for easy/normal/hard. Thus max skill at the sweet spot still has up to 3° error at max range; the seed determines lateral sign and contest/spill rolls.
- Feel assessment: the meter has a clear timing window and longer/deviant kicks widen the error. The charge plateau is deliberate to satisfy the specified 1.2 s full-charge time and the 1.5× rollover test, but the prose does not define whether charge should plateau or continue changing after reaching full; confirm whether to retain this interpretation. The 15 m chip looks like a tall lob with the shared 12 m apex; no rule was changed, and a KIK-02 proposal is in `docs/prd-change-proposals.md`.
- User-control handoff after a kick selects the user-team player nearest the landing point, as specified by the task assumption. This is exercised by integration tests but has not had physical-controller playtesting.
- Verification commands from the repository root: `godot --path godot` then choose **Kick Test** or **Kicking Scenarios**; `godot --headless --editor --path godot --quit`; `godot --headless --path godot -s addons/gut/gut_cmdln.gd -gexit`; `godot --path godot -s scripts/tools/capture_m3b_screenshots.gd`. On Windows, use `godot_console.exe` for headless commands when output is needed.
- No significant architecture decision requiring an ADR was introduced. Do not start M4 until the human confirms.

## M3a — Ball, Carrying, and Passing (locally complete; hosted CI unavailable)

- [x] `Ball` and `BallShadow` render carried, in-flight, and loose states; `BallFlight` supplies straight ground travel, parabolic Z, three decaying bounces, and frictional rolling.
- [x] Possession, carried offsets for all eight facings, meter-based pickup/catch/interception, seeded tie-breaking, pass catch/spill, and control handoff are wired in `MatchController`.
- [x] `PassingSystem` implements fixed-tick hold distance, joystick/cone targeting, live eligibility diagnostics, lateral/backward-only selection, seeded accuracy/interception/catch, and the AI-facing `request_pass` API.
- [x] The Pass HUD includes hold fill, target ring, aim/cone/forward-limit preview, cancel shake and generated beep; touch, in-goal, dead-ball, and spill signals are surfaced in the dev UI.
- [x] DevMain includes Passing Test and a Scenarios selector for all 15 fixtures. The clearly temporary `DevSupportBehavior` holds an attacking support line; fixture runs use the same JSON for scripted input and headless integration tests.
- [x] Automated GUT coverage includes the full legacy regression, 1,000 seeded no-forward fuzz layouts, deterministic models, carry/pickup/zones/interception/catch/spill, and all 15 fixture target/outcome runs.
- [x] Desktop screenshots cover the Passing Test formation, ball/shadow arc, target ring, long hold, cancellation, loose rolling, touch, and in-goal debug states; see `docs/m3a-visual-checklist.md`.
- [x] Final local regression: 64 GUT tests and 268,574 assertions pass on Godot 4.7.2 / GUT 9.7.1; the existing scenario-fixture float/int comparison warning remains.
- Requirement coverage: `CAM-01`, `CTL-02`, `DEV-04/05/12/14`, `INF-04`, `KIK-01/02/03/04` (ball flight and zone detection only), and `PAS-01`–`PAS-08`.
- M3a values and tuning notes: 60 Hz input; tap threshold 0.15 s; full hold 0.60 s; 5–30 m requested distance; 50°/90°/180° cones; 12 px forward tolerance; pass speed `max(240, 480 + 2×passing − 3×distance_m)` px/s; error `((2 + max(0,100−passing)×0.08) × (distance_m/30)^0.75)` degrees; interception `clamp(0.02 + (distance_m/30)×0.32×(0.5 + 0.35×mean(agility,speed)),0,1)`.
- Pickup/catch/intercept radii are 1.5/1.8/0.9 m; catch height limit 2.5 m and pressure radius 4 m. Landing uses 3 bounces of 0.34 s, height decay 0.46, speed decay 0.62, then 240 px/s² roll friction and a 6 px/s stop threshold.
- Catch chance is `clamp(0.97 − 0.018×accuracy_error_deg + 0.002×agility − 0.45×pressure, 0.25, 0.99)`, where pressure linearly falls from 1 to 0 over 4 m.
- Feel assessment: passes are low, quick and directionally forgiving at short range; long throws trade speed and accuracy for distance and expose a rising interception chance. The 4 m pressure radius can sharply reduce close catches. These are first-pass curves, not PRD-specified numeric formulas; tune after interactive playtesting.
- Final player-size default remains 64 world units / 2.0× (M2.1 fallback selection documented above). No kicking logic or native/EAS build was added/run.
- Verification is local only: Godot 4.7.2 / GUT 9.7.1. This workspace is not a Git checkout, so hosted CI could not be triggered; interactive manual input was not available in this unattended run.

## M2.1 — Player Scale and Sprite Upgrade (locally complete; final preset 2.0×)

- [x] Final preset selected as 64 world units (2.0×), from 32 art pixels in a 40 × 40 frame; feet anchor is `(20, 40)`. Selection follows the documented visual recommendation because the user was unavailable to answer the preset question.
- [x] Body-derived display size, hitbox, separation, shadow, user marker, name spacing, stride, off-screen arrow, physical-height estimate, and screen-height estimate respond to four live presets.
- [x] Deterministic alpha-indexed sheet now has five authored directions plus three exact mirrors; idle/run/carry frame counts are 4/6/6 and run playback follows current speed and body-relative stride.
- [x] Palette shader selects three-tone skin/hair/kit ramps; six skin tones, eight hair colors, three hairstyles, and two facial-hair shapes are represented. Existing kit-contrast swap remains active.
- [x] Sprite Viewer opens from DevMain and displays all direction/animation combinations, the six-frame run strip, palette variation, national-color samples, contrast swap, raw-index debug, and native/4× zoom.
- [x] Grass detail, pitch line weights, backdrop pixels, meter-grid details, and goalpost projection use `PITCH_ART_PX=3`; goalpost bases remain separate from the player-occluding upper layer.
- [x] Screenshots cover all four size presets on 16:9 and 19.5:9, Sprite Viewer, native/4× crops, team comparison, and pitch/goalpost detail; see `docs/m2-visual-checklist.md`.
- [x] PRD edits are proposed, not applied, in `docs/prd-change-proposals.md`.
- [x] Full headless GUT suite passes locally: 39 tests, 267,425 assertions; one pre-existing float/int fixture warning remains.
- [x] Desktop 30-player stress run (600 frames, seed 7): 60 FPS sustained after startup; aggregate player-update average 2.7581 ms, worst sample 6.2690 ms.
- Hosted CI cannot be triggered or inspected because this workspace is not a Git checkout; no native or EAS builds were run, as required.
- Requirement coverage: `ART-01`, `ART-02`, `ART-03`, `ART-04`, `ART-06`, `PLY-05`, `MKR-01/02`, `DEV-12/14`, `CAM-03`, and `FLD-02/03/04/12`.
- Visual assessment: the generated sprites are more readable and shaded, but remain procedural stand-ins rather than finished artist-drawn 16-bit art. Fractional 1.5× scaling shows slight uneven pixel widths in close crops; 2.0× is the cleanest compromise and is now the selected default.

## M2 — Players and Controls (locally complete; hosted CI pending)

- [x] Typed `PlayerDefinition`, `TeamDefinition`, and `MatchDefinition` parsers validate the sample bridge payload; starter order assigns positions 1–15 and preserves the 8 reserves.
- [x] Seeded `AttributeGenerator` applies position bias and bounded ±8 per-attribute variation; dev ratings are NZ 85 and AU 55.
- [x] `dev_static.json` defines all 15 formation offsets in meters; loader mirrors attack-left positions and clamps them to pitch bounds.
- [x] Thirty `RugbyPlayer` entities spawn from `match.start`; typed attributes drive stamina-aware movement, 8-way facing, separation, hitboxes, and animation.
- [x] Indexed procedural sprite atlas and palette shader support team kits, six skin tones, eight hair colors, three hairstyles, and two facial-hair shapes; away kit swaps when contrast is below 3:1.
- [x] Live keyboard/gamepad/virtual joystick input, fixed-tick button events, control switching, live settings, seed-recorded replay, marker, and tested off-screen arrow are implemented.
- [x] Desktop screenshots cover the full lineup, all movement directions, avatars and contrast swap, marker/arrow, left-handed controls, and both aspect presets; see `docs/m2-visual-checklist.md`.
- [x] Full GUT suite passes on Godot 4.7.2 / GUT 9.7.1: 33 tests, 679 assertions (one float/int comparison warning in the scenario fixture test).
- [x] Two desktop 30-player stress runs (600 frames each, seed 7) finished at 60 FPS after startup; aggregate player-update averages were 2.4703–2.6833 ms and worst samples were 4.4480–6.4580 ms.
- Requirement coverage: `PLY-01/02/05`, `ATT-01/02`, `FRM-06`, `ART-02` (M2 subset), `ART-03/04/06/07`, `INP-01/02/04/06`, `CTL-01`, `MKR-01/02`, `DEV-03/08/12/14`, and `NFR-03`.
- Movement positions and speeds are isotropic pixels and px/s; at 24 px/m along x and 14 px/m across y, equal px/s corresponds to different m/s on each axis. This is intentional per `FLD-04`.

### M2 movement and control values

- Fixed-step simulation: 60 Hz. Maximum speed: `160 + effective Speed` px/s (Speed 100 = 260 px/s, about 10.8 m/s along x; Speed 50 = 210 px/s).
- Acceleration: `340 + 4.6 × effective Agility` px/s². Turn limit: `3 + 0.05 × effective Agility` rad/s. Sharp cuts lose up to 45% speed for low Agility, with a 55% minimum cut factor.
- Sprint threshold: 70% of max speed. Stamina drain: base 13/s, scaled by stamina attribute; recovery: base 5/s, scaled by stamina attribute. Effective Speed/Agility/Strength use the `1.0 at ≥60` to `0.7 at 0` stamina penalty.
- Hitbox radius: 22 px. Joystick dead zone/radius: 0.2 / 120 px. Gameplay buttons: 160 px reference diameter; control scale range 0.75–1.5.
- The initial movement tuning is responsive at the 60 Hz desktop simulation rate; low-agility sharp cuts are deliberately less effective and stamina reduction is gradual. Playtesting should tune cut loss and stamina drain/recovery together.

### M2 verification limits

- Hosted CI cannot be triggered or inspected from this workspace because it is not a Git checkout. No native or EAS builds were run, as required for M2.
- A physical gamepad was not available for manual input testing; its input path is implemented alongside keyboard and mouse-emulated touch.

## M1 — Pitch and Camera (locally complete; hosted CI pending)

- [x] `PitchModel` defines pitch markings, dash segments, goal-post geometry, zones, and coordinate helpers.
- [x] Pitch rendering uses generated layers, a single palette resource, and separated goal-post base/upper layers.
- [x] Match scene placeholders and documented `CAM-03` z-order are in place.
- [x] Horizontal-only smooth look-ahead camera and kick-zoom hook are implemented.
- [x] Pitch Test target, coordinate/zone overlay, meter grid, attack-direction toggle, and window presets are implemented.
- [x] Desktop screenshots captured for all seven required views; see `docs/m1-visual-checklist.md`.
- [x] M1 GUT test cases added in `godot/tests/test_pitch_model.gd`.
- [x] GUT suite passes on Godot 4.7.2 (16 tests, 299 assertions).
- [x] Headless pitch coordinate checks pass; all seven required desktop screenshots were regenerated and inspected.
- [x] Camera tests verify look-ahead sign, horizontal clamping, and full pitch-width visibility across 19.5:9, 20:9, 16:9, and 4:3 presets.
- [x] Final standalone DevMain/editor verification.
- Requirement coverage: `FLD-01`–`FLD-07`, `FLD-10`–`FLD-14`, and `CAM-01`–`CAM-03`. The current PRD defines no `FLD-08` or `FLD-09`.

### M1 values and layer order

- Reference viewport: 1920 × 1080; `PITCH_ART_PX=3`; pitch 980 × 2880 world units; scale 24 × 14 px/m.
- `CAM_LERP=6`, `CAM_LOOKAHEAD_PX=180`, base/kick zoom 1.0/0.9. Inspection screenshot zooms are test-tool-only constants.
- `CAM-03` z-order: backdrop (-100) → grass (-80) → markings (-60) → ruck overlay (-40) → goal-post bases (-20) → shadows and ground marker (0) → Y-sorted entities (10) → post uppers (20) → kick overlay (40) → HUD and screen-space off-screen arrow (CanvasLayer 100).
- PRD currently has no `FLD-08` or `FLD-09` entries; these are noted as absent in the visual checklist rather than inferred.

### M1 verification notes

- Windows GUI `godot.exe` can suppress headless script output; use `godot_console.exe` for local checks. The vendored GUT dependency was updated to 9.7.1 for Godot 4.7.2.

## M0 — Foundations

## Foundations

- [x] Repository structure for `app/`, `godot/`, `schema/`, `docs/`, and `tools/`
- [x] Expo development-build TypeScript setup
- [x] Godot 4 project with nearest-neighbor texture filtering
- [x] Reference analysis and derived field constants
- [x] Embedding fallback ADR
- [x] Bridge JSON Schema and codegen
- [x] TypeScript and Godot bridge proof
- [x] Desktop DevMain scene and LocalTransport
- [x] Mock App panel and MockGodotBridge
- [x] Shared schema fixtures and scenario runner skeleton
- [x] Mouse-touch emulation and 19.5:9 / 16:9 presets
- [x] F1 developer overlay and headless --fast runner
- [x] GUT axis helper tests
- [x] Headless M0 axis fallback checks pass locally
- [ ] iOS native/WASM build verification (requires macOS/iOS environment)
- [x] Android native project prebuild completed locally
- [ ] Android emulator/device runtime verification

## Requirement IDs

- `ARCH-01/02/03/05/06`: Expo/Godot architecture and fallback recorded
- M0 provisional `FLD-01/04/11` values have been superseded by M1 approved design dimensions (see `docs/reference/retrobowl-analysis.md`).
- `MAT-02/NFR-01`: match bridge pause/resume proof; device timing remains to verify
- `REF-01/02`: supplied measurements and palette recorded
- `NFR-03/05`: typed envelopes and engine error placeholder
- `DEV-01/02/03/04/05/06/07/08/09/10/11/13/14`: desktop dev scene, transports, mock app, overlay skeleton, scenario fixtures, headless runner, replay skeleton, shared fixtures, mock bridge, content parity, and desktop verification

## Open questions

- PRD has no `FLD-08` or `FLD-09` entries; see the M1 visual checklist for how these gaps are handled.
- Verify the updated Godot/GUT workflow on hosted CI after the branch is available.
- Confirm native iOS/Android builds and replace or retain the WebView fallback.
- Confirm all CI commands on a hosted runner with Android and Godot paths.
