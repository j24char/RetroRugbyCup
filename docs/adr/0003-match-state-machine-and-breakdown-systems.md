# ADR 0003: Match State Machine Slice and Scene-Independent Breakdown Systems

- Status: Proposed for M4 (pending human review)
- Date: 2026-12-06
- Requirements: PRD 7.3, `TKL-01`–`TKL-11`, `BRK-01`–`BRK-08`, `REC-01`–`REC-04`, `CTL-01`

## Context

M4 adds the first match states and the core tackle/breakdown mechanic. AGENTS.md asks for rule systems that can be tested without scenes, for fixed-tick determinism, and for a state machine that M5 can extend.

## Decision

- `MatchStateMachine` (a `RefCounted` in `scripts/match/`) holds a `TRANSITIONS` table. M4 contains only `OPEN_PLAY → TACKLE_RESOLUTION`, `TACKLE_RESOLUTION → OPEN_PLAY | BREAKDOWN`, and `BREAKDOWN → OPEN_PLAY`. Invalid transitions are rejected with a `transition_rejected` signal; valid ones emit `state_changed(previous, current, sub_state)`. M5 adds states by extending the table.
- The rules live in pure or scene-free classes under `scripts/systems/`:
  - `TackleModel`, `BreakdownModel`, `RuckGeometry`, `RecoverySystem`, and `ControlSwitchModel` are pure functions or tick counters.
  - `TackleSystem` and `BreakdownSystem` hold references to `RugbyPlayer` but never touch the scene tree.
  - `TackleBreakdownFlow` (in `scripts/match/`) is the glue that `MatchController` calls once per fixed tick, before the ball update.
- Every timer is an integer tick count at 60 Hz (`SimTicks`). Gameplay randomness uses only `MatchRng`.
- Breakdown fixtures run through one code path (`BreakdownScenarioRunner.apply` and `step_ticks`) for the visual dev menu, headless GUT, and screenshot capture.

## Consequences

- The 89/90-tick boundary, the 84-tick reset, recovery priority, and the transitions are unit-tested without a scene. Integration tests drive the real scene in fixed ticks with deterministic results.
- M6 will plug the ruck offside check into `OffsideGate` and use the roll-away records. M7 will replace `DevDefenderBehavior` and `DevBreakdownJoiner` with real AI. M8 will consume the stat signals.
- Player separation is now limited to teammates (opponents and grounded or bound players are ignored), so contact between a carrier and a tackler is possible.

## M5 update (2026-12-07)

- `TRANSITIONS` now covers the PRD 7.3 match flow:
  - `BOOT`, `PRE_KICKOFF_SETUP`, `KICKOFF_IN_FLIGHT` (also used for drop-outs), and `DROP_OUT_SETUP`;
  - `BALL_IN_TOUCH`, `LINEOUT_SETUP`, and `LINEOUT_IN_FLIGHT`;
  - `TRY_SCORED`, `CONVERSION`, and `DROP_GOAL_SCORED`;
  - `HALF_TIME`, `FULL_TIME` (with the sub-states `extra_time_pending`, `shootout_pending`, and `final`), and `SHOOTOUT`.
- `SCRUM_SETUP` is an M5 stub that hands the ball to the 9; M6 replaces it.
- `TACKLE_RESOLUTION` may also go to `BALL_IN_TOUCH` (the carrier steps out during a lunge) and to `TRY_SCORED` (the carrier crosses the line during a lunge).
- `MatchFlow` (`scripts/match/match_flow.gd`) owns the restarts and periods. `MatchClock` and `Scoreboard` are pure helpers. All three share the single state machine with `TackleBreakdownFlow`.
- `MatchController.set_piece_ball_lock` stops catches, pickups and interceptions while the flow owns the ball (set-piece setups, the lineout throw, kicks at goal, and scores).
