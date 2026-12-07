# M5 plan: Match Flow

There is no `PROMPT_M5.md`, so this plan derives M5 from PRD §15 ("state machine, running clock, scoring (try dive, user-kicked conversion perpendicular to the try line, drop goal with bounce), kickoffs, drop-outs, lineouts, formations, half-time/full time, extra time and shootout") and the matching rules in §7.

**Exit-criterion change (human instruction, 2026-12-07):** the criterion "full match playable; 100-match seeded headless soak with no soft-locks" is **bypassed**. Real AI is M7, so the CPU team does not play open play in M5. In its place, M5 is verified by:

- per-rule scenario fixtures;
- unit tests for every state-machine transition;
- an **event-driven restart soak**. It runs seeded matches where tries, touch, dead balls, drop goals and tackles are injected by a dev script. Every set piece is executed by the real flow, and every match must reach `FULL_TIME` without any state lasting more than 30 s.

## Decisions carried in from M4

- `BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED` stays `false`; it is still the human's decision.
- **BRK-07 soft-lock fix:** if PICK UP has been available to the user for `BRK_TIMEOUT_S` (6 s) without being pressed, the 9 picks the ball up automatically. This is the recommended option; it is a one-constant change if you prefer otherwise.

## Tasks

1. **State machine (PRD 7.3):**
   - States: `BOOT`, `PRE_KICKOFF_SETUP`, `KICKOFF_IN_FLIGHT` (sub-state `kickoff` or `drop_out`), `OPEN_PLAY`, `TACKLE_RESOLUTION`, `BREAKDOWN`, `BALL_IN_TOUCH`, `LINEOUT_SETUP`, `LINEOUT_IN_FLIGHT`, `TRY_SCORED`, `CONVERSION`, `DROP_GOAL_SCORED`, `DROP_OUT_SETUP`, `SCRUM_SETUP` (**M5 stub**: it awards the ball to the 9 of the awarded team; M6 implements the scrum), `HALF_TIME`, `FULL_TIME`, `SHOOTOUT`.
   - Penalty, mark, and advantage states are M6.
   - Every transition is unit-tested, and invalid transitions are rejected.
2. **Clock (MAT-01..03):**
   - A fixed-tick running clock (`halfLengthSeconds` from the config; standalone default 60 s).
   - It is paused only for half and full time and for kicks at goal (conversion aiming and flight, shootout).
   - At 0 the period ends at the next dead-ball moment: touch, a score after its conversion, a dead ball in-goal, a scrum award, or a ruck ball recovered. The maximum overrun is `OVERRUN_MAX_S = 10`.
3. **Scoring (SCR-01..05):**
   - **Try:** the standing carrier enters the opponent's in-goal (not in touch), plays the `dive` animation (`TRY_DIVE_S`), and grounds the ball at the dive end point (touching the line counts). That gives 5 points, then the conversion.
   - **Conversion:**
     - It is taken from the perpendicular spot at the same y as the grounding point, 12 m out by default.
     - The joystick adjusts the distance between 2 and 40 m.
     - The user's team **must** kick it with the meter (no skip). The CPU kicks automatically with the real kick model (accuracy from kicking, difficulty, distance).
   - **Drop goal:** M3b's bounce mechanic; a goal scores 3.
   - After any score the conceding team kicks off (SCR-04/05).
4. **Kickoffs (KO-01..06) and formations (FRM-01/02/06/07):**
   - `kickoff_kicking.json` and `kickoff_receiving.json`.
   - Setup jog capped at `SETUP_MAX_S = 3`, after which players snap into place.
   - The primary kicker kicks from (50, 35); the user uses the meter and the CPU kicks automatically 15–30 m deep.
   - Outcomes:
     - less than 10 m: scrum stub to the receivers at the centre;
     - into touch on the full: lineout at halfway for the receivers;
     - dead: 22 m drop-out by the receivers.
   - The home team kicks off the match. The other team kicks off the second half. After a score, the conceding team kicks off.
5. **Drop-outs (KO-05):**
   - Triggered when the ball goes dead in a team's in-goal from the opponents' kick or play, or when the kickoff goes dead.
   - Taken from the centre of the defending team's 22, with the same formation logic and outcomes as a kickoff.
6. **Touch and lineouts (TCH-01..07, FRM-03):**
   - The ball or the carrier enters touch. The lineout goes to the team that did not last touch the ball, at the exit point clamped to x ∈ [5, 95].
   - Lines use the `lineout.json` formation, and the hooker throws.
   - The user throws with PASS hold: tap = front, medium = middle, long = back. The CPU chooses a jumper by weighted random.
   - Contest odds are 90/80/70% for front/middle/back, adjusted by the strength difference. The catching team's 9 receives the ball and the user controls the 9.
7. **Half-time and full time (MAT-01/04, DEV-07):**
   - Teams switch ends at half-time, with a short break.
   - At full time the engine emits `match.full_time` with a schema-valid `MatchResult` (player, team and squad stats stay empty until M7/M8), writes `user://last_result.json`, and prints a summary.
   - **Knockout draws:** sudden-death extra time (2 × 60 s, first score wins; kicked off by the team that did not kick off the second half), then a conversion shootout (3 kicks each from the 22, centred, then sudden death). `decidedBy` records the stage.
8. **Bridge events:** `match.score`, `match.half_time`, `match.full_time`.
9. **HUD (11.5):** a top scoreboard with team names and colours, score, clock, and period, plus banners (`TRY!`, `CONVERSION!`, `DROP GOAL!`, `TOUCH`, `HALF TIME`, `FULL TIME`).
10. **Dev tools:**
    - Cheats: F5 jumps the clock to the last 10 s, F6 skips to half-time, F7 teleports the carrier near the try line, F8 forces touch.
    - **Match Flow Scenarios** in DevMain, with 20+ fixtures under `godot/tests/scenarios/match_flow/` that run both visually and in GUT.
    - A headless restart soak (`scripts/tools/run_match_flow_soak.gd`) with 100 matches; GUT runs a 10-match subset.
11. **Docs:** an M5 section in `PROGRESS.md`, `docs/m5-visual-checklist.md` with screenshots, ADR 0003 updated, and AGENTS.md commands updated.

## Out of scope (M6 and later)

Penalties, marks, advantage, real scrums, knock-ons and offside; CPU open-play AI; injuries and substitutions; stats. The **native-build integration checkpoint** at the end of M5 (DEV-12) needs the human's machine, so it is listed, not run.
