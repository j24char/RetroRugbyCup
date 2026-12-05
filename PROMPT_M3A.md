# Prompt: Milestone M3a (Ball, Carrying, and Passing)

> Paste everything below the line into your coding agent **after M2.1 is complete and you have confirmed the final player size preset**. M3 is split in two: this is **M3a (ball, carrying, passing)**. **M3b (kicking: oscillating meter, hold-to-charge, trajectory overlay, goal check, drop goal)** comes next.

---

You are continuing work on **Retro Rugby Cup**. Source of truth: `PRD.md`. Working rules: `AGENTS.md`. Re-read PRD Sections 4.6, 7.6 (CTL-02), 7.9 (KIK-01 to KIK-04 only), 7.10 (all of Passing), 7.12 (INF-04/05 context only), 8, and 15 (M3), plus the **Orientation and coordinates** section of `AGENTS.md`. Check `docs/PROGRESS.md`, `docs/prd-change-proposals.md`, and `constants.gd` for the **final player size** chosen after M2.1 (`PLAYER_BODY_HEIGHT_PX`, `PX_PER_METER_Z`).

## Goal

Complete **M3a**: a ball that is carried, passed, intercepted, caught, spilled, and rolls loose, with the two-node (ground shadow + height) rendering, and a `PassingSystem` that implements PRD 7.10 exactly: joystick sets direction, **button hold time sets distance**, only **lateral or backward** targets, release fires the pass. **No kicking, tackles, rules, AI, or scoring yet.**

This milestone is **desktop-only** (PRD DEV-12/DEV-14). Do **not** run any native or EAS build.

## Design decisions to follow

- **Ball state:** exactly one of `CARRIED` (by a player), `LOOSE`, `IN_FLIGHT` (pass now; kick in M3b), `DEAD`. Single holder or loose (CTL-02).
- **Positions:** ball ground position in px (like players). **Height Z in meters**, rendered as a vertical pixel offset of `Z × PX_PER_METER_Z`.
- **Two-node ball (KIK-01/02/03):** `BallShadow` always at Z = 0 and travels in a **strictly straight line** (`Vector2.lerp`) from origin to landing point; `Ball` sprite sits above the shadow at `Z(t) = 4 × H × t × (1 − t)`, scaling up slightly near the apex. Build this as a reusable `BallFlight` that takes `(origin, target, apex_m, duration)` so **M3b kicks reuse it**. Passes use a small apex (about 0.5 to 1.5 m, growing with distance).
- **Rule distances are in meters** (pickup, catch, intercept) and converted with the axis helpers, so they are anisotropic on screen by design.
- **Pass numbers are starting values** (in `constants.gd`, tunable, report the feel): `PASS_SPEED_PX_S ≈ 480 + 2.0 × passing`; accuracy error grows with distance and shrinks with `passing`; interception probability grows with distance and with the defender's `agility`/`speed`.
- Constants from PRD Section 13 apply as written: `PASS_CONE_DEG = 50`, `PASS_TAP_MAX_S = 0.15`, `PASS_HOLD_FULL_S = 0.60`, `PASS_MIN_M = 5`, `PASS_MAX_M = 30`, `PASS_FORWARD_TOLERANCE_PX ≈ 0.5 m` equivalent, `JOY_DEADZONE = 0.2`, `CATCH_Z_MAX_M = 2.5`.
- **Randomness:** all pass accuracy, interception, and catch rolls use a **seeded RNG** from a `MatchRng` owned by `MatchController` (create a minimal `MatchController` and `MatchRng` if they do not exist yet). No global `randf()`.

## Tasks

Do these in order, one PR (or commit group) per task, referencing requirement IDs.

### 1. Ball entity and `BallFlight`
- `Ball` (with `BallShadow`) in `YSortEntities`, rendered per the CAM-03 layer order (shadow below entities, ball Y-sorted by its **ground** position so it layers correctly with players).
- Pixel-art ball sprite (oval, 16-bit style consistent with the players, with simple spin frames for flight) generated in code, palette-light so it stays visible on grass. Scale it relative to `PLAYER_BODY_HEIGHT_PX`.
- `BallFlight`: linear ground motion plus parabolic height as above. After landing, a **bounce model**: `N` bounces with height and speed decay, then rolling with friction until it stops (all decay/friction values in constants). Unit-testable without a scene.
- Ball states and signals: `picked_up(player)`, `released`, `landed`, `bounced`, `stopped`, `entered_touch(point)`, `entered_in_goal(side)`, `went_dead`. Use `PitchModel` zone helpers for touch and in-goal detection. **Detection only**: do not implement lineouts, tries, or restarts (M5).

### 2. Possession and carrying
- Carried ball follows the carrier, positioned per the `carry` overlay offsets for the current facing direction (from M2.1), and the carrier's animation switches to `carry`.
- **Pickup:** a standing, non-grounded player within `PICKUP_RADIUS_M` (meters, via axis helpers) of a `LOOSE` ball and at low height can pick it up; if two players qualify, the nearest wins, ties broken by seeded RNG. Add placeholders for grounded/injured flags (excluded from pickup and passing) that later milestones will set.
- Dev actions: spawn ball at a position, give the ball to a chosen player, drop the ball, kick the ball loose with a random impulse (dev only).
- Camera now **tracks the ball** (CAM-01) with the existing look-ahead, with the dev toggle from M2 to switch to the controlled player.

### 3. `PassingSystem` (`passing_system.gd`, pure logic, no scene dependencies)
Implement PRD 7.10 exactly:
- **PAS-01:** the Pass button controls it. **The pass fires on release.** Track hold duration `t` in fixed-timestep ticks.
- **PAS-02 targeting:**
  1. `attackDir` is `(±1, 0)`; lateral is the y direction; backward is against `attackDir`.
  2. Joystick vector `J` normalized; below `JOY_DEADZONE`, default to the lateral side of the nearest teammate.
  3. Candidates: teammates excluding the passer, **grounded players, and injured players**.
  4. **Eligibility (no forward passes):** eligible only if `dot(candidate.pos − passer.pos, attackDir) <= PASS_FORWARD_TOLERANCE_PX`.
  5. Distance from hold time: if `t <= PASS_TAP_MAX_S` then `D = 0`, else `D = lerp(PASS_MIN_M, PASS_MAX_M, clamp((t − PASS_TAP_MAX_S) / (PASS_HOLD_FULL_S − PASS_TAP_MAX_S), 0, 1))` (meters, converted with the axis helpers along the pass direction). Keep eligible candidates within a cone of `PASS_CONE_DEG` around `J`; pick the one whose distance from the passer is **closest to `D`** (D = 0 gives the nearest; ties go to the nearer). If none, widen the cone to **90°, then 180°**. If still none, the pass is **cancelled**.
  6. If `J` points **forward** (along `attackDir`), use only the lateral (y) component of `J`; if that is ~0, choose the nearest eligible teammate beside or behind.
- **PAS-03:** while the button is held, a **target ring** shows the currently selected candidate, updating live as the joystick and hold time change (ring pulses or the selection preview also shows the `D` target as a small marker on the aim line).
- **PAS-04:** passes are fast and flat; speed and accuracy depend on `passing`; **longer passes are slower, less accurate, and easier to intercept**. Interception: a defender within `INTERCEPT_RADIUS_M` of the flight line gets a probabilistic chance (seeded); an interceptor becomes the carrier.
- **PAS-05:** after a pass, **user control switches to the receiver**. Passing requires the passer to be in state `CARRYING`.
- **PAS-06:** no pass can ever be forward. The code path must not be able to select an ineligible target.
- **Cancelled pass:** a visible "no pass" shake on the HUD button/ring and a placeholder sound; the ball is retained.
- **Catching:** the receiver catches if within `CATCH_RADIUS_M` of the ball when `Z <= CATCH_Z_MAX_M`; success depends on pass accuracy error, the receiver's `agility`, and pressure (nearest defender distance). A **failed catch spills the ball loose** with a direction biased along the pass direction; record whether the spill went **forward, backward, or sideways relative to `attackDir`** and emit `ball_spilled(direction, team)` (data for M6's knock-on rule; **do not** implement scrums or knock-on penalties now).
- **PAS-08:** an AI-facing API `request_pass(passer, target_distance_m, direction)` that applies the same eligibility filter (no hold timing). No AI behavior yet.

### 4. HUD wiring
- Wire the **A: PASS** button: pressed → hold meter ring fills from `PASS_TAP_MAX_S` to `PASS_HOLD_FULL_S`; release → fire. Show the target ring and aim marker. Contextual button C and KICK remain placeholders (M3b wires KICK).
- Buttons stay ≥ 160 reference units and honor `controlsScale` and `leftHanded`.

### 5. Dev tools and scenarios (PRD DEV-04/05)
- Add **Passing Test** to `DevMain`: user team in an attacking echelon behind and beside the carrier, defenders as static obstacles. Include a **temporary, clearly marked `DevSupportBehavior`** (teammates jog along `attackDir` at the carrier's speed, keeping their offsets) so passes are testable while moving. It is throwaway; M7 replaces it with real AI.
- Dev overlay additions: pass candidate list with eligibility result (and why a candidate was rejected), the cone, the forward-eligibility line through the passer, `D` in meters and px, hold time, ball state, ball `Z`, flight progress, interception/catch rolls and probabilities.
- **Scenario runner:** implement the JSON scenario format (positions, velocities, `attackDir`, ball state, seed, scripted input: joystick vector and hold duration, expected result: selected target id or `cancelled`, receiver outcome). Add at least **15 passing scenarios** under `godot/tests/scenarios/passing/`, runnable visually from the `Scenarios` menu **and** headlessly by GUT.

### 6. Tests (GUT, headless)
- **PAS-07 required cases:** tap selects the nearest eligible; a medium hold selects the second candidate when one exists at that distance; a max hold selects the furthest eligible in the cone; no eligible candidate cancels; forward joystick uses only the lateral component.
- **Eligibility:** forward players are never selected; the boundary at `PASS_FORWARD_TOLERANCE_PX` (just inside is eligible, just outside is not); grounded and injured players are excluded; the passer is excluded.
- **Cone widening:** 50° → 90° → 180° sequence with fixtures that need each step.
- **Hold-to-distance mapping:** `D` at `t = 0`, `t = PASS_TAP_MAX_S`, mid hold, `t = PASS_HOLD_FULL_S`, and beyond (clamped).
- **Both attack directions:** every targeting scenario passes mirrored for `attackDir = −1`.
- **Fuzz:** 1,000 seeded random layouts and inputs: **no selected target ever has a forward component beyond the tolerance.**
- **Tie-break:** equal distance picks the nearer to `D`, then the nearer to the passer.
- **Flight and accuracy:** flight time is monotonic in distance; accuracy error rises with distance and falls with `passing`; interception probability stays within [0, 1] and rises with distance; all deterministic for a given seed.
- **`BallFlight`:** shadow is exactly linear; `Z(0) = Z(1) = 0`; apex at `t = 0.5` equals `H`; bounces decay and the ball eventually stops.
- **Ball and zones:** touch detection at the touchline boundary; in-goal detection past each try line; `went_dead` past the dead-ball line.
- **Pickup:** pickup radius is in meters (the same radius reaches farther in px along x than along y); the nearest eligible player wins; grounded players cannot pick up.
- **Carrying:** the ball follows the carrier and uses the correct overlay offset for each of the 8 facings.
- **Control switch:** after a pass, control moves to the receiver; after an interception, the interceptor becomes the carrier.
- **Spill direction:** a spill classified forward/backward/sideways relative to `attackDir` for both attack directions.
- **Determinism:** the same seed and the same recorded input produce an identical outcome across two runs.
- **Regression:** all M1, M2, and M2.1 tests still pass.

### 7. Documentation
- Update `docs/PROGRESS.md` (M3a requirement IDs covered; constants added; feel notes).
- Add `docs/m3a-visual-checklist.md` with desktop screenshots in `docs/screenshots/m3a/`: ball on the pitch with shadow and height, a pass in flight (mid-arc), target ring on a candidate, a long-hold pass skipping to a farther candidate, a cancelled pass, a loose ball rolling, and ball in touch/in-goal detection with the debug overlay.

## Constraints
- Follow `AGENTS.md`: constants file only (no inline tunables), typed GDScript, seeded RNG only, small PRs, requirement IDs in commits.
- **No kicking, tackles, breakdown, AI behavior, scoring, lineouts, scrums, or any rules.** Do not build anything from PRD 7.17 or the Non-Goals. Touch/in-goal are **detection only**.
- Passing logic lives in a scene-independent `PassingSystem`; in-match rules stay in Godot.
- Original art only. **No native build, no EAS build.**

## Exit criteria (all must be true)
- `godot --path godot` → **Passing Test**: the user carries the ball, holds PASS while steering the joystick, sees the target ring update live, and releases to pass. A short tap goes to the nearest eligible teammate in that direction; longer holds go farther; **no pass ever goes forward**; with nothing eligible the pass is cancelled with visible feedback.
- The ball visibly rises above its straight-line shadow during a pass, lands, bounces, and rolls to a stop when loose; the camera tracks it.
- Interceptions and dropped catches happen (seeded) and behave as specified; control switches to the receiver or interceptor.
- Touch, in-goal, and dead-ball detection signals fire correctly (shown in the overlay).
- 15+ passing scenarios run visually and headlessly; every test in Task 6 passes; CI is green.
- `docs/m3a-visual-checklist.md` and `docs/PROGRESS.md` are complete.

## When you finish, report
1. What you built (by task number) and requirement IDs covered.
2. The exact commands to run Passing Test, the scenarios, and the tests.
3. Final constants (pass speed, accuracy and interception curves, bounce/friction, pickup/catch/intercept radii) and how the passing feels. Say what you would tune.
4. Anything in PRD 7.10 you found ambiguous or hard to implement as written.
5. Open questions. **Do not start M3b (kicking) until I confirm.**
