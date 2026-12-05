# Prompt: Milestone M3b (Kicking)

> Paste everything below the line into your coding agent **after M3a is complete and you have confirmed it**. This finishes Milestone M3.

---

You are continuing work on **Retro Rugby Cup**. Source of truth: `PRD.md`. Working rules: `AGENTS.md`. Re-read PRD Sections 4.6, 5.2 (FLD-12 posts), 7.2 (SCR-02, SCR-03), 7.5 (KO-03 to KO-06), **7.9 (all of Kicking and ball physics)**, 7.13 (PEN-01 range only), 8, 10 (CAM-02), 13, and 15 (M3), plus the **Orientation and coordinates** section of `AGENTS.md`. Review the M3a outputs: `BallFlight`, `Ball`/`BallShadow`, `PassingSystem`, the scenario format, the carry/pickup code, and `constants.gd`.

## Goal

Complete **M3b**: all kicking mechanics. That means the **oscillating power meter** for placed kicks, **hold-to-charge** kicks in open play (grubber, chip, touch-finder/punt), the **trajectory overlay** (ground trace line plus dashed parabolic arc), the **goal check** through the posts, the **drop kick with bounce**, **catching kicks** (including contests and spills), and the kick camera pull-out. **No scoring state, restarts, lineouts, tackles, AI behavior, or referee rules yet.** Kicks report results through signals; later milestones consume them.

This milestone is **desktop-only** (PRD DEV-12/DEV-14). Do **not** run any native or EAS build.

## Design decisions to follow

- **Reuse `BallFlight`** (ground-linear shadow, `Z(t) = 4 × H × t × (1 − t)`). Arcing kicks use **`KICK_APEX_HEIGHT_M = 12`** (meters, rendered with `PX_PER_METER_Z`). **The apex height is the same for all arcing kicks; only the distance changes** (KIK-02). **Grubbers are ground-rolling kicks**, the one exception.
- **Kick range:** `KICK_MAX_RANGE_M = 25 + 0.45 × kicking` (KIK-22). Distances are in meters along the kick direction, converted with `m_to_px_dir`.
- **Two input modes (PRD 7.9):**
  - **Mode A (oscillating meter)** for kickoff, drop-out, conversion, penalty goal, and drop goal: aim with the joystick, a meter sweeps 0 to 100%, **tapping locks the power**, which sets the distance along the trace line.
  - **Mode B (hold-to-charge)** for open-play kicks: hold KICK, the trace line and dashed arc extend in real time, the charge runs 0 to 100% **and rolls over to 0%** while held, **release executes**.
- **Kick types by charge (Mode B):** `< 0.25` low **Grubber**; `0.25 to 0.60` **Chip**; `≥ 0.60` **Touch-finder / territorial punt**. `distance = charge × KICK_MAX_RANGE_M`.
- **Kick contexts:** `OPEN_PLAY`, `KICKOFF`, `DROP_OUT`, `CONVERSION`, `PENALTY_GOAL`, `DROP_GOAL`. **Only** `CONVERSION`, `PENALTY_GOAL`, and `DROP_GOAL` are evaluated for the goal check; every other context reports `through_posts = false`.
- **Drop goal (SCR-03):** the ball is dropped and must **bounce** (`DROP_BOUNCE_S = 0.35`) before being struck; during that window the kick can be **interrupted** (a hook for tackles later). An un-bounced strike never scores.
- **After a kick, user control switches to the user-team player nearest the landing point** `[ASSUMPTION; report how it feels]`.
- **Randomness:** accuracy, catch contests, and spills use the seeded `MatchRng`. No global `randf()`.
- **Starting values** (all in `constants.gd`, tunable, report feel): meter sweep period about 1.2 s (triangle wave), `KICK_CHARGE_FULL_S` about 1.2 s, accuracy sweet spot near 0.85 power, accuracy error that grows with distance from the sweet spot, with kick distance, and with difficulty, and shrinks with `kicking`.

## Tasks

Do these in order, one PR (or commit group) per task, referencing requirement IDs.

### 1. Kick data model and results
- `KickContext`, `KickType` enums and a `KickResult` (emitted with a `kick_resolved` signal): context, type, kicker, origin, intended target, actual landing point, lateral error (degrees), flight time, `bounced_before_strike` (drop kicks), `reached_ko_min` (kickoff/drop-out), `through_posts` and `posts_side`, landing zone (via `PitchModel`), and the goal-check details (`Z` at the plane, `y` at the plane).
- A pure `KickModel` (no scene dependencies) with: range formula, charge to type mapping, charge sawtooth/rollover math, accuracy error model, and the goal check. All unit-testable.

### 2. Mode A: oscillating meter (KIK-20 to KIK-23)
- A `KickMeter` UI: triangle-wave sweep 0 to 100% with a visible **sweet-spot marker**; **a tap on the B (KICK) button locks the power** (keyboard `K`). Before locking, the **joystick aims** the reticle (direction); the trace line and arc preview follow the aim and the current meter value.
- Lock → kick animation → ball launches at the contact frame. Accuracy error is applied as a lateral angle (KIK-21).
- Kickoff and drop-out additionally compute `reached_ko_min` (`KO_MIN_DISTANCE_M = 10`, measured from the kick spot to the receiving team's 10 m line) and report it; **do not** implement scrum/restart consequences yet.

### 3. Mode B: hold-to-charge (KIK-30 to KIK-32)
- Holding **B (KICK)** while carrying starts charging: the charge meter runs 0 to 100% and **rolls over to 0%** (sawtooth) while held; the joystick sets the direction. The trace line and dashed arc extend in real time; the kick **type label** (Grubber / Chip / Touch-finder) updates as the charge crosses 0.25 and 0.60.
- **Release executes** the kick at `charge × KICK_MAX_RANGE_M`. Requires the kicker to be `CARRYING` and standing. A kick cannot be started while PASS is held (and vice versa).
- **Grubber:** ground-rolling kick with small low hops that decay and roll with low friction (no 12 m arc). Chip and Touch-finder use the fixed-apex arc.
- Expose `interrupt_kick()` (usable during wind-up and the drop-bounce window) for later tackle/charge-down logic; do **not** implement charge-downs.
- **AI-facing API:** `request_kick(kicker, kick_type, target, context)` that skips the meter and applies the same accuracy model scaled by difficulty. No AI decisions yet.

### 4. Trajectory overlay (`KickTrajectoryOverlay`, KIK-10)
- Custom `_draw()`: a **solid/dotted ground trace line** from the kicker to the predicted landing point, and a **dashed parabolic arc** drawn above it, updating in real time as power/charge or aim changes. Use the same `BallFlight` math as the real flight so the preview is truthful (the preview shows the intended target, not the random error).
- A landing marker (ring) on the ground; optionally a faint cone showing the accuracy spread for the current kicker.
- Kick camera: call `set_kick_zoom(true)` while aiming/charging/in flight and ease back after the ball is caught, stops, or goes dead (CAM-02). The camera tracks the ball during flight. Keep the full pitch width visible.

### 5. Goal check, posts, and drop goal (KIK-05, SCR-03)
- **Goal check:** for contexts `CONVERSION`, `PENALTY_GOAL`, `DROP_GOAL`, evaluate the ball's ground position at the moment it crosses the **try-line plane (x = 0 or 100) of the posts the kicker's team attacks**; it scores iff `y` is strictly between the uprights (`UPRIGHT_SPACING_M = 5.6`, centered at y = 35, i.e., 32.2 to 37.8) **and** `Z` at that moment is **above the 3 m crossbar**. Kicking toward a team's own posts never scores.
- Because the apex is fixed at 12 m, the arc must be high enough at the plane: with `Z(t) = 4 × 12 × t × (1 − t) ≥ 3`, a kick must land at least about **1.072 times the distance to the posts**. This is intended; add a test with exact numbers.
- Posts react visually when a kick passes through (a small flash or banner is enough). **Do not** award points; emit `kick_resolved` with `through_posts`.
- **Drop kick flow:** a contextual `DROP` button (slot C) appears for the carrier within `DROP_GOAL_RANGE_M = 45` of the opposing posts; pressing it drops the ball, it bounces (`DROP_BOUNCE_S`), then the kick executes using Mode A. `bounced_before_strike` must be true for `DROP_GOAL` to be eligible; otherwise `through_posts = false`.
- **Geometry helpers (used by M5/M6; implement and test now):**
  - `conversion_spot(grounding_pos, attack_dir, distance_m)`: the spot on the line **perpendicular to the try line through the grounding point, into the field of play** (same y as the grounding point; x moved from the try line toward halfway by `distance_m`), with `CONV_DEFAULT_D_M = 12`, adjustable between `CONV_MIN_D_M = 2` and `CONV_MAX_D_M = 40`, clamped inside the pitch.
  - `penalty_goal_in_range(kicker, spot, attack_dir)`: within `PENALTY_GOAL_MAX_RANGE_M = 30 + 0.3 × kicking` and within `PENALTY_GOAL_MAX_ANGLE_DEG = 60` of the posts' center line.

### 6. Catching kicks, contests, and spills (KIK-40, KIK-41)
- A kicked ball can be caught by the **nearest eligible player of either team** within `CATCH_RADIUS_M` of the **shadow** at landing time when `Z <= CATCH_Z_MAX_M`. Contested catches resolve with a seeded roll weighted by `strength`, `speed`, and `agility`. A catch on the full by a defender emits `caught_on_full(player, inside_own_22)` for M6's mark rule (detect only; **do not** implement marks).
- A failed catch **spills** the ball (reuse M3a's spill classification: forward, backward, sideways relative to the team's `attackDir`) and emits `ball_spilled`. **No scrum/knock-on logic yet.**
- Because there is no AI yet, add a **temporary, clearly marked `DevChaseBehavior`**: nearest players of both teams run to the landing point so contests are visible; the user-team player nearest the landing point becomes the controlled player (per the design decision). Throwaway; M7 replaces it.

### 7. Sprites and HUD
- Extend the sprite generator and `docs/sprite-spec.md` with **`kick_punt`, `kick_place`, `kick_drop`** (3 frames each, 5 authored directions + mirror, same 16-bit style and palette indices). The ball launches on the contact frame.
- HUD: the **B: KICK** button wires to Mode A (tap locks) and Mode B (hold charges). Show the meter (sweet spot, current value, locked value), the kick type label, and the `DROP` contextual label on C when in range. Buttons keep ≥ 160 reference units and honor `controlsScale`/`leftHanded`. Placeholder kick SFX (procedural thump).

### 8. Dev tools and scenarios (PRD DEV-04/05)
- **Kick Test** in `DevMain`, with a menu to start from: kickoff (center spot), 22 m drop-out, conversion (pick a grounding point; joystick adjusts the distance along the perpendicular line), penalty goal (pick a spot; shows in-range/out-of-range), drop goal, and open-play carrier (Mode B). Sliders for kicker `kicking` and difficulty. Both attack directions.
- Dev overlay additions: charge/meter value, kick type, intended vs actual landing, lateral error, `Z` at the try-line plane, goal-check pass/fail with the reason (outside uprights, too low, wrong posts, no bounce), `reached_ko_min`, catch contest rolls.
- Add at least **20 kick scenarios** under `godot/tests/scenarios/kicking/` (JSON: kicker, attributes, attack direction, context, input as meter-lock power or charge duration + aim vector, seed, expected landing tolerance, expected `through_posts`/type/flags), runnable visually from `Scenarios` **and** headlessly by GUT.

### 9. Tests (GUT, headless)
- **Range and types:** `KICK_MAX_RANGE_M` formula (e.g., kicking 100 gives 70 m, kicking 50 gives 47.5 m); charge to type at the exact boundaries (0.249 grubber, 0.25 chip, 0.599 chip, 0.60 punt); `distance = charge × range`.
- **Rollover:** charge value at `t`, at full, at 1.5× full (sawtooth wraps to 0), and release behavior after rollover.
- **Apex:** every arcing kick has the same apex regardless of distance; grubbers have none; shadow motion is exactly linear.
- **Goal check (both try lines, both attack directions):** passes when `y` is just inside the uprights and `Z` is just above 3 m; fails just outside either upright, just under 3 m, when landing short of the plane, and when kicking toward the kicker's own posts; the **1.072x distance threshold** with exact numbers.
- **Contexts:** `OPEN_PLAY`, `KICKOFF`, `DROP_OUT` never report `through_posts`; `DROP_GOAL` requires `bounced_before_strike`; an interrupted drop never launches.
- **Kickoff minimum:** `reached_ko_min` is false at 9.99 m and true at 10.0 m for both kicking directions.
- **Accuracy:** error is deterministic for a seed; decreases with higher `kicking`, increases with distance and with distance from the sweet spot, and scales with difficulty; zero-error limit matches the intended target.
- **Conversion spot:** same y as the grounding point, x moved toward halfway by `d`, clamped to `[2, 40]`, correct at both try lines, stays inside the pitch for grounding points near the corners.
- **Penalty range helper:** boundaries for distance and angle; range grows with `kicking`.
- **Catching:** catch only when `Z <= CATCH_Z_MAX_M` and within `CATCH_RADIUS_M` (meters, anisotropic in px); contest is deterministic per seed; `caught_on_full` flags inside/outside own 22 correctly for both teams; failed catch emits spill with the correct direction class for both attack directions.
- **Camera:** `set_kick_zoom` toggles during aim/flight and eases back; the full pitch width stays visible.
- **Determinism:** the same seed and the same recorded input reproduce identical `KickResult`s.
- **Regression:** all M1, M2, M2.1, and M3a tests pass.

### 10. Documentation
- Update `docs/PROGRESS.md` (M3b requirement IDs, constants added, feel notes, the user-control-after-kick assumption).
- Add `docs/m3b-visual-checklist.md` with desktop screenshots in `docs/screenshots/m3b/`: meter with sweet spot, trace line and dashed arc, a punt in flight with the kick camera pulled out, grubber rolling, chip, a successful conversion through the posts, a miss under the bar, a drop kick sequence, catch contest, and the goal-check debug overlay.
- Note in `docs/PROGRESS.md` how **short arcing kicks look with the fixed 12 m apex** (a 15 m chip is a tall lob). Do **not** change the rule; if it looks bad, add a proposal to `docs/prd-change-proposals.md` (e.g., a minimum arc ratio) for me to decide.

## Constraints
- Follow `AGENTS.md`: constants only, typed GDScript, seeded RNG only, small PRs, requirement IDs in commits.
- **No scoring state, restarts, lineouts, scrums, tackles, referee/infraction logic, or real AI.** Do not build anything from PRD 7.17 or the Non-Goals. Kick results are **signals only**.
- Kick logic lives in the scene-independent `KickModel`; in-match rules stay in Godot.
- Original art only. **No native build, no EAS build.**

## Exit criteria (all must be true)
- `godot --path godot` → **Kick Test**: every start option works. Mode A: aim, watch the meter sweep, tap to lock, and the ball flies to the previewed landing point plus seeded error. Mode B: hold to see the trace line and arc grow and the type label change, roll over at 100%, release to kick; grubber rolls, chip and punt arc at the fixed apex.
- The ball visibly rises over its straight-line shadow; the kick camera pulls out and returns.
- Goal check works exactly as specified, including the too-low case, the post-width boundaries, the wrong-posts case, and the drop-kick bounce requirement; non-goal contexts never report a goal.
- Contested catches, spills, and `caught_on_full` signals work; `DevChaseBehavior` makes them visible.
- Conversion-spot and penalty-range helpers behave per spec (tested).
- 20+ kick scenarios run visually and headlessly; every test in Task 9 passes; CI is green.
- Kick animations exist for all directions and look consistent with the player sprites; `docs/m3b-visual-checklist.md` and `docs/PROGRESS.md` are complete.

## When you finish, report
1. What you built (by task number) and requirement IDs covered.
2. The exact commands to run Kick Test, the scenarios, and the tests.
3. Final constants (meter period, sweet spot, accuracy curves, charge time, grubber behavior) and how the kicks feel. Say what you would tune.
4. How short arcing kicks look with the fixed apex, with screenshots, and any proposal.
5. Anything in PRD 7.9 that was ambiguous or hard to implement as written.
6. Open questions. **Do not start M4 until I confirm.**
