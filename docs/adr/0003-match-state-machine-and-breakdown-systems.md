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

## M6 update (2026-12-08)

- `TRANSITIONS` adds `PENALTY_AWARDED`, `PENALTY_OPTIONS`, `MARK_CALLED`, `FREE_KICK_OPTIONS`, `KICK_AT_GOAL`, `KICK_TERRITORY`, `TAP` and `SCRUM_RESOLUTION`. The live states (`OPEN_PLAY`, `TACKLE_RESOLUTION`, `BREAKDOWN`) may whistle to `PENALTY_AWARDED` or `SCRUM_SETUP`. `SCRUM_SETUP` now always goes through `SCRUM_RESOLUTION`.
- **Advantage** (INF-10) is a referee sub-state inside the live states, not a master state. This lets tackles and rucks continue during advantage without duplicating the live states. `RefereeManager.has_advantage()` exposes it, and the HUD shows `ADVANTAGE <TEAM>`.
- `RefereeManager` (`scripts/referee/`) holds the rule state (last played, ruck lines, kick chase, advantage, mark window). `RefereeModel` holds the pure rules. Both run only when `MatchFlow.enabled`, so the M3/M4 dev modes and fixtures are unchanged.
- The referee rolls its **own seeded RNG** (match seed + 7919) for fumbles, scrums and CPU marks. Turning it on therefore never shifts the `MatchRng` sequence the M3–M5 systems and fixtures depend on.
- Hooks into the M3/M4 code:
  - `MatchController.ball_played` and `pass_launched` signals;
  - the existing `ball_spilled`, `caught_on_full` and `kick_resolved` signals;
  - `OffsideGate.on_join` (the M4 placeholder), called with the joiner's pre-snap position;
  - `TackleBreakdownFlow.fumble_resolver`;
  - the tackle attempt's `drive_direction_m`. The tackler overlaps the carrier at contact, so geometry measured then is unreliable.
- Any transition from live play to a dead-ball state ends the referee's phase (advantage, chase, mark window). Each set piece starts clean.

## M7 update (2026-12-08)

- **No new master states.** The AI, injuries and substitutions run inside the existing states. The substitutions menu is a `MatchFlow` pause (`sub_menu_open`): the controller still advances `simulation_tick` and consumes input, but no player moves and the clock holds the `sub_menu` pause reason.
- **AI placement in the tick:** `MatchAI.update()` runs last in `MatchController._physics_process`, after `match_flow.step`, so its move commands win for every player except the user's (the joystick wins there). It runs in the live states and `KICKOFF_IN_FLIGHT`; set pieces stay with `MatchFlow`'s formations.
- **Own seeded RNGs:** the AI (match seed + 4241) and injuries (match seed + 1543) never touch `MatchRng` or the referee RNG, so M3–M6 fixtures are unchanged.
- **Opt-in:** a real match (Play match, the AI soak) turns the AI, injuries and subs on through the match payload (`ai`, `injuries`, `subs`; default on). Fixtures default them off and turn them on per fixture (`injuries`, `subs`, `autoInjuries`).
- **Injury hub:** injuries are dealt with on entry to the stoppage states `BALL_IN_TOUCH`, `PENALTY_AWARDED`, `SCRUM_SETUP`, `MARK_CALLED`, `DROP_OUT_SETUP`, `HALF_TIME` and `PRE_KICKOFF_SETUP`. CPU teams replace at once; a user team gets the required menu.
- **Injured and off-field players:** `RugbyPlayer.set_body_state` keeps an injured player in `injured_down` (and an off-field player off) whatever a set piece asks. `player_by_number` and the formations skip off-field players. With no reserves left a key slot is covered by a spare outside back (numbers swapped), so set pieces always have a 2, 9 and 10.
- **INF-01 revised after playtesting (human decision, 2026-12-08):** players getting back onside after a tackle are never penalised, and CPU players never concede ruck offside. Only the **user-controlled player** concedes it, by moving into contact with the tackled player (within `RUCK_CONTACT_M` = 2 m) while beyond his team's ruck line, or by joining the ruck from in front. A player who was already in contact when control switched to him must step away first. This replaces the M6 "crossing the line from onside" rule and the short-lived M7 0.3 s grace.

## M8 update (2026-12-13)

- **Stats are an observer.** `StatsTracker` is a `MatchFlow` subsystem built from existing signals (score, kicks, passes, tackles, rucks, turnovers, whistles) plus an O(1) per-tick carry/line-break check. It never changes match state or uses an RNG, so earlier fixtures are unchanged.
- **One source for the result.** `MatchFlow.build_result()` fills `playerStats` and `teamStats` from the tracker and the squad's minutes, and the stats panel reads the same dictionary, so the screen and the bridge payload cannot disagree.
- **Minutes exclude overrun:** the squad stops counting once the clock has expired.
