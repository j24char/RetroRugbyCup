# Milestone Progress

## M5 — Match Flow (locally complete with the full-match exit criterion bypassed; awaiting human review)

No `PROMPT_M5.md` existed, so the scope was derived from PRD §15 and §7 in `docs/m5-plan.md`.

**Bypassed by human instruction (2026-12-07):** the exit criterion "full match playable; 100-match seeded headless soak with no soft-locks". The CPU team does not play open play until M7 AI. Replacement verification:
- 28 match-flow fixtures;
- a full transition-table test;
- a **100-match restart soak**. Each match is driven by the temporary `DevMatchAutopilot`, which injects tries, touch, kicks, tackles and drop goals. Every set piece runs through the real flow.

- [x] **State machine (PRD 7.3):**
  - 17 states: `BOOT`, `PRE_KICKOFF_SETUP`, `KICKOFF_IN_FLIGHT`, `OPEN_PLAY`, `TACKLE_RESOLUTION`, `BREAKDOWN`, `BALL_IN_TOUCH`, `LINEOUT_SETUP`, `LINEOUT_IN_FLIGHT`, `TRY_SCORED`, `CONVERSION`, `DROP_GOAL_SCORED`, `DROP_OUT_SETUP`, `SCRUM_SETUP` (M5 stub), `HALF_TIME`, `FULL_TIME`, `SHOOTOUT`.
  - The table drives everything. All 289 from/to pairs are tested: each is either accepted and signalled, or rejected with no state change.
- [x] **Clock (MAT-01..03):**
  - Fixed-tick `MatchClock`. Each period's clock starts when its kickoff is struck and runs through whistles and restart setups.
  - It pauses for kicks at goal (conversion aiming and flight, shootout) and at half and full time.
  - At 0 the period ends at the next dead-ball moment: touch, a score after its conversion, a dead ball in-goal, a scrum award, or a recovered ruck. Overrun is capped at `OVERRUN_MAX_S` = 10 s (600 ticks, tested at 599/600).
- [x] **Scoring (SCR-01..05):**
  - **Try:** the standing carrier crosses the opposing try line (touching it counts) and plays the 3-frame `dive` animation for 0.35 s, grounding up to 1.2 m further on. That is 5 points, `TRY!`, then the conversion.
  - **Conversion:**
    - It is taken on the perpendicular through the grounding point, 12 m out, with the joystick adjusting the distance (2–40 m).
    - The user **must** kick it with the meter; there is no skip, and the clock stays frozen while they line it up.
    - The CPU uses `KickModel.cpu_goal_probability` (kicking, distance, angle, difficulty), and the kick is flown through or wide accordingly.
  - **Drop goal:** a bounced drop goal through the posts scores 3; an un-bounced strike never scores.
  - The conceding team kicks off after every score.
- [x] **Kickoffs and drop-outs (KO-01..06, FRM-01/02/06/07):**
  - Data formations `kickoff_kicking.json` and `kickoff_receiving.json`; the setup jog is capped at 3 s, then players snap into place.
  - The primary kicker kicks: the user with the meter, the CPU 15–30 m deep. Home kicks off the match, away the second half, and the conceding team after a score.
  - Kickoff outcomes:
    - less than 10 m: scrum stub at the centre;
    - into touch on the full: lineout at halfway;
    - dead: 22 m drop-out by the receivers.
  - A drop-out is taken from the centre of the 22 when the ball goes dead in a team's in-goal from the opponents.
- [x] **Touch and lineouts (TCH-01..07, FRM-03):**
  - Touch happens when the carrier is on or over the touchline or the ball crosses it. The throw goes to the team that did not last touch the ball, at x clamped to [5, 95].
  - `lineout_throwing.json` and `lineout_defending.json` place two lines 1 m apart, 5–15 m from touch.
  - The user's PASS hold picks the front, middle or back jumper by line depth. The CPU picks 50/30/20.
  - The contest is 90/80/70% ± 0.004 per strength point (clamped 0.40–0.97). The winning team's 9 receives the ball, and `lineout_resolved(throwing_team, won)` is emitted for M8.
- [x] **Half-time, full time, extra time and shootout (MAT-04, DEV-07):**
  - Ends switch at half-time.
  - At full time the engine emits `match.full_time` with a schema-shaped `MatchResult` (stats objects stay empty until M7/M8), writes `user://last_result.json`, and prints a summary.
  - **Knockout draws** go to 2 × 60 s sudden-death extra time (kicked off by the team that did not kick off the second half), then a 3-each conversion shootout from the 22 with sudden death.
  - The bridge events `match.score`, `match.half_time` and `match.full_time` all pass through `BridgeAPI`.
- [x] **HUD (11.5):** a top scoreboard with team names, score, clock, period and the shootout tally, plus banners (`KICK OFF`, `TRY!`, `CONVERSION!`, `DROP GOAL!`, `TOUCH`, `LINEOUT`, `SCRUM`, `22 DROP-OUT`, `HALF TIME`, `EXTRA TIME`, `KICK SHOOTOUT`, `FULL TIME`).
- [x] **Dev tools:**
  - DevMain **Play match** now runs the full flow; **Players Test** stays free-roam.
  - **Match Flow Scenarios** has 28 fixtures under `godot/tests/scenarios/match_flow/`; they run visually and headlessly.
  - Cheats: F5 jumps the clock to the last 10 s, F6 ends the period, F7 moves the carrier to the try line, F8 moves the carrier to touch.
  - Tools: `run_match_flow_scenarios.gd`, `run_match_flow_soak.gd`, and `capture_m5_screenshots.gd`.
- [x] **M4 follow-up (soft lock):** if PICK UP has been available to the user for `BRK_USER_AUTO_PICKUP_S` = 6 s without being pressed, the 9 picks up automatically (tested at exactly 360 ticks). `BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED` is unchanged (`false`) pending the human's decision.
- [x] **Tests:**
  - **143 GUT tests pass**: all 28 match-flow fixtures, models, clock, scoring, shootout, lineouts, formations, the conversion clock freeze, the setup cap, bridge events and the `MatchResult` shape, the soft-lock guard, and a 4-match soak subset. All M1–M4 tests still pass.
  - **100-match restart soak:** `run_match_flow_soak.gd -- --matches=100 --seed=1` → 100/100 finished, 0 failures (no state over 30 s, no unfinished match), 257.3 simulated minutes; decidedBy regulation 95, extra_time 5. States seen: every state except SCRUM_SETUP (stub only reached by short kickoffs) and SHOOTOUT (this seed's extra-time games all produced a score; SHOOTOUT is covered by mf-27 and the GUT shootout tests, and an earlier 100-match run on the pre-final build reached it 3 times).
- Requirement coverage: PRD 7.3 (M5 slice); `MAT-01`–`MAT-04`; `SCR-01`–`SCR-05` (penalty goals arrive with M6 menus); `KO-01`–`KO-06`; `FRM-01`, `FRM-02`, `FRM-03`, `FRM-06`, `FRM-07`; `TCH-01`–`TCH-07`; `DEV-04` (cheats); `DEV-05`; `DEV-07`; the bridge events.
- **Not run:** the native-build integration checkpoint at the end of M5 (`DEV-12`). It needs your machine (iOS needs macOS), and cloud EAS builds need your approval.

### Playtest fixes after M5 (2026-12-07)
- **Player heads had holes.** The shader showed unselected hairstyle and facial-hair pixels as transparent, and those layers overlapped the face and outline.
  - The head is now a solid rounded rectangle.
  - Optional layers sit inside the face and don't overlap each other.
  - The shader shows hidden layers as skin.
  - The atlas was regenerated.
- **Ball spin.**
  - The ball now spins only while it is travelling after a kick (`Ball.mark_kicked()`, called on every kick launch), and the spin ends when the ball comes to rest.
  - Passes, lineout throws, spills, drop-goal bounces and a still ball never spin.
- **Tests:** `test_ball_spin_and_head_sprites.gd` (6 tests).

### M5 constants

`OVERRUN_MAX_S 10`, `EXTRA_TIME_PERIOD_S 60`, `HALF_TIME_BREAK_S 3`, `SETUP_MAX_S 3`, `TRY_DIVE_S 0.35`, `TRY_DIVE_DISTANCE_M 1.2`, `SCORE_CELEBRATION_S 1.5`, `BALL_IN_TOUCH_PAUSE_S 1`, `SCRUM_STUB_PAUSE_S 1.5`, `CPU_SET_PIECE_DELAY_S 0.8`, CPU kickoff depth 15–30 m (±15 m lateral), CPU drop-out depth 25–40 m, lineout jumpers #4/#5/#6 at 6/9/12 m, lineout chances 0.90/0.80/0.70, `SHOOTOUT_KICKS_EACH 3` from 22 m.

CPU goal probability: `clamp(0.55 + 0.004·(kicking − 50) − 0.008·max(d − 15, 0) − 0.004·|angle°| + {easy −0.08, hard +0.08}, 0.10, 0.95)`.

### M5 decisions and assumptions to confirm

1. **Scrums are an M5 stub.** A short kickoff, a drop-out kicked dead, or a ball made dead in a team's own in-goal shows `SCRUM` and gives the ball to the awarded team's 9 at the mark. M6 replaces this with SCM rules.
2. **Extra time is first-score-wins.** A try in extra time ends the match at once, with no conversion.
3. **Shootout:** home kicks first, kicks alternate, and the PENALTY_GOAL goal check is used from the 22, centred.
4. **The clock starts at each period's kickoff strike** and runs through all later restarts. MAT-02 "from kickoff" was read as "from the kick".
5. **Touch rules:** a kick crossing the touchline in the air counts as touch where it crossed. There is no 50:22 and no "kicked out on the full from outside the 22 → lineout back at the kick". Those PRD-absent laws are not added.
6. **CPU conversions** roll `cpu_goal_probability`, then fly the ball through or wide. The user's conversions use the full meter and accuracy model.
7. **The sample standalone config uses `halfLengthSeconds: 60`.** The bridge schema enum only allows 120/180/300; this is a pre-existing mismatch. Should 60 be added to the schema for standalone testing?


## M4 — Tackle, Breakdown, and Ball Recovery (locally complete; awaiting human review before M5)

- [x] **Task 1 (`TKL-04`, `BRK-02`, `ATT-02`):** `PlayerStates` adds `tackling`, `stumbling`, `grounded_tackled`, `grounded_tackler`, `grounded_rolled`, `ruck_bound`, and `getting_up` beside `idle`/`running`/`carrying`. The M3a `is_grounded` flag is now derived from the state (its setter is kept for older fixtures). Grounded/bound/getting-up players cannot move, tackle, pass, kick, catch, intercept, or pick up, and are excluded from passing candidates. Timed states count fixed ticks. Tackling, being tackled, joining, and staying bound in a ruck cost stamina.
- [x] **Task 2 (`TKL-01`–`TKL-06`):** `TackleModel` (pure) and `TackleSystem` (one attempt at a time, resolved on the contact tick). C is TACKLE for the user, with a 0.3 s press buffer. The controlled user defender also auto-tackles inside 0.6 m. D is EVADE, which is either a sidestep or a fend. A successful tackle grounds both players, places the ball (`ON_GROUND_AT_BREAKDOWN`), and records `BP`. `collision`, `fumble_check_requested`, `tackle_made`, `tackle_missed`, and `evade_succeeded` are emitted. They are data only: no injuries, fumbles, or knock-ons.
- [x] **Task 3 (`TKL-10`, `TKL-11`):** C becomes ROLL AWAY for a user tackler while `assistedRollAway` is off. The setting is on by default, which rolls the user's tackler automatically. AI tacklers roll automatically and fail 2% / 6% / 12% of the time (hard / normal / easy). The tackler rolls along y and stays grounded. `is_in_ruck_channel()` is exposed, and the channel is drawn in the dev overlay. At 1.5 s a record `{tackler_id, team, in_channel, rolled, failed_roll, tick}` is emitted for M6. There is no penalty.
- [x] **Task 4 (`BRK-01`–`BRK-08`):** `BreakdownModel` (pure tick counters) and `BreakdownSystem` (zone, joining through an `OffsideGate` that always allows in M4, bound counts, turnover hold timer, `BRK_MIN_S`, the `BRK-07` timeout contest, and resolution). They emit `ruck_resolved(attacking_team, retained)` and `turnover_won(team)`. The ellipse, channel, and BP marker are drawn on the ground layer. A subtle pixel-art turnover bar sits above the ruck in all builds. N_att/N_def and the timers appear when F1 is on.
- [x] **Task 5 (`REC-01`–`REC-04`):** `RecoverySystem.pick()` chooses the 9, then the 10, then the nearest standing unbound teammate (ties use the seeded RNG). The recoverer is re-picked if it becomes unavailable mid-run. The recoverer is driven to the ball with an arrive behaviour. For the user, PICK UP needs `PICKUP_RADIUS_M` and `BRK_MIN_S`, and it switches control to the recoverer. A CPU recoverer picks up 0.5–2.0 s after arriving. On resolution the bound players release, the tackled player and tackler get up (`GET_UP_S`), and play returns to `OPEN_PLAY`. A turnover cancels recovery.
- [x] **Task 6:** `MatchStateMachine` (`OPEN_PLAY` ⇄ `TACKLE_RESOLUTION` → `BREAKDOWN` → `OPEN_PLAY`) emits `state_changed` and `transition_rejected`. See ADR 0003. `MatchController` owns `team_in_possession` and `attack_dir_by_team`. Possession flips on turnovers and interceptions in `_assign_ball_carrier`.
- [x] **Task 7 (`CTL-01`, `INP-02/03`, `ART-06`):** Defending control auto-switches to the defender nearest the carrier (or the ball during a breakdown). It switches only for a gain of more than 2 m after 0.5 s in control, or at once if the current defender goes down. D is SWITCH and cycles by distance; repeated presses within 1 s step down the list, and a manual switch holds for 1.5 s. Slot C shows ROLL AWAY > PICK UP > RUCK > TACKLE > DROP. Eight new animations (23 frames) are generated for 5 authored directions plus mirrors. The atlas is now 48 columns (1920 × 320). The Sprite Viewer has an M4 gallery.
- [x] **Task 8 (`DEV-04/05`):** DevMain has **Breakdown Test** and **Breakdown Scenarios**. The setup panel offers user role, carrier case (12 / 9 / 9 with the 10 injured), attack direction, difficulty, joiner counts and delays, run or instant arrival, seed, the outnumbered flag, and `assistedRollAway`. R restarts the test. The temporary `DevDefenderBehavior` and `DevBreakdownJoiner` are clearly marked for replacement in M7. There are **34 fixtures** in `godot/tests/scenarios/breakdown/`; they run from the menu and headlessly.
- [x] **Task 9:** 42 new GUT tests (125 total). They cover the model, the 89/90-tick boundary, the reset at 84 ticks, the flag, BRK_MIN, the timeout, the zone ellipse, the channel in both directions, recovery priority in both directions, the PICK UP flow, CPU delay, turnovers and control for both user roles, stumbling, joining, signals, roll-away (manual, assisted, and AI statistics), user auto-tackle, determinism, all fixtures, the sprites, and the **200-sequence soak**. The soak result was 132 retained, 61 turnovers, and 7 sequences ending in a dead ball, with no state held over 15 s. All M1–M3b tests still pass.
- [x] **Task 10:** This section, `docs/m4-visual-checklist.md` (12 screenshots), `docs/sprite-spec.md`, ADR 0003, and the AGENTS.md commands.
- Requirement coverage: `TKL-01`–`TKL-06`, `TKL-10`, `TKL-11` (no penalty), `BRK-01`–`BRK-08` (`BRK-02` offside is a stub `OffsideGate`), `REC-01`–`REC-04`, `CTL-01`, `INP-02/03` (contextual C/D), `ATT-02` (tackle/ruck stamina costs), `ART-06`, `DEV-04/05/12/14`, and the PRD 7.3 M4 slice. `INF-03`/`INF-05` are data hooks only.
- Final local regression on Godot 4.7 / GUT 9.7.1: **125 tests pass** (about 95 s headless, most of it the soak). The pre-existing float/int fixture warning remains. No native or EAS build was run, and hosted CI was not triggered (changes are uncommitted in the working tree).

### Playtest fixes (2026-12-07)

- **Kick preview arc drawn upside down (M3b bug):** `KickTrajectoryOverlay._arc_point` added the height in screen-down y, so the dashed arc dipped below the ground trace. It is now subtracted. The M3b screenshots were re-captured.
- **Ball never left the kicker (M3b bug):** on the contact tick the ball was still at the kicker's feet and below `CATCH_Z_MAX_M`. `_try_catch_kick` therefore let the kicker (or a nearby teammate) "catch" it at once, so the meter locked but the carrier kept the ball. Now the kicker cannot catch his own kick while it is in flight. Nobody can catch it until it is `KICK_CATCH_MIN_DISTANCE_M = 3` m from the kick origin.
- **Collision box larger than the player:** the old circular hitbox (radius 0.2× body height, drawn at the feet) and the invisible 1.5× body-height separation radius (about 4 m along x) are replaced by one shoulders-to-knees box. It spans art rows 15–32, is 16 art px wide (torso), and scales with the size preset; at 2.0× it is 32 × 34 px. The Area2D `RectangleShape2D`, the debug draw (now over the sprite), and teammate separation all use this box. Players push apart only while their boxes overlap. Tackle, pickup and catch ranges remain meter-based rule distances (PRD), not this box.
- Tests: `test_kick_and_hitbox_fixes.gd` adds 3 tests: the arc is above the ground, a live kick leaves the kicker for open play/kickoff/penalty, and the hitbox extent and separation. The two M2 hitbox assertions now check the box. GUT: 128/128 pass, including all breakdown fixtures and the soak.

### M4 tackle formula (`TKL-02`)

`eff(x)` is the ATT-02 stamina-adjusted attribute (×1.0 above 60 stamina, falling linearly to ×0.7 at 0). Tackling itself is not stamina-scaled, per ATT-02.

```
attack = 0.60·tackling + 0.40·eff(tackler.strength)
resist = 0.40·eff(carrier.strength) + 0.35·eff(carrier.agility) + 0.25·eff(carrier.speed)
p      = 0.70 + 0.60·(attack − resist)/100 + angle + 0.12·(tacklers − 1)
angle  = +0.10 front-on (cos ≥ 0.5 vs carrier heading), 0 side, −0.15 rear (cos ≤ −0.5)
p      = clamp(p, 0.15, 0.95); success when MatchRng.randf() ≤ p, rolled on the contact tick
```

Equal 60-rated players give p = 0.70 from the side, 0.80 front-on, and 0.55 from behind. Tacklers are standing defenders within `TACKLE_RADIUS_M` of the carrier at contact.

### M4 constants (all in `constants.gd`)

- Tackle: `TACKLE_RADIUS_M 1.2`, user auto-tackle `0.6`, C range `2.5` with a `0.3 s` buffer, `TACKLE_DURATION_S 0.35`, contact `0.15 s` (9 ticks), reach at contact `1.8 m`, lunge `5 m/s`, `TACKLER_STUMBLE_S 0.8`, `GET_UP_S 0.8`. `BALL_PLACEMENT_OFFSET_M 0.6` toward the attackers' own line. The tackler lands 0.9 m behind and 0.4 m to the side of BP, which is inside the channel.
- Evade: the sidestep window is `0.10–0.30 s` before contact, linear in stamina-adjusted agility (6–18 ticks). The flick must be within ±60° of perpendicular to the defender at press time. A successful sidestep adds a 3 m/s lateral burst. Fend: defender in front within `1.8 m`, press within `0.30 s` of contact, `p = clamp(0.5 + 1.2·(eff(str_c) − mean(eff(str_t), tackling_t))/100, 0.10, 0.90)`.
- Stamina: tackle −4, tackled −5, join −2, bound −3/s.
- Breakdown: `BREAKDOWN_RADIUS_M 3`, `BRK_MIN_S 0.6` (36 ticks), `TURNOVER_HOLD_S 1.5` (90 ticks), `BRK_TIMEOUT_S 6` (360 ticks), `BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED false`. Joiners snap to 1.2 m from BP when binding.
- Roll-away: `ROLL_AWAY_S 1.5`, `RUCK_CHANNEL_W_M 2`, channel length 5 m behind the ball, 1.6 m/s, 0.3 m clearance, assisted start after 0.2 s.
- Recovery: CPU delay `0.5–2.0 s` (30–120 ticks), arrival slack 0.6 m, arrive slowdown inside 3 m.
- Control: hysteresis 2 m, minimum hold 0.5 s, manual hold 1.5 s, cycle reset 1.0 s.

### Control-after-tackle assumption and feel notes

- **Attacking:** when the user's carrier is tackled, control goes to the nearest standing, unbound teammate that is not the recoverer, so the 9 runs in under AI. In practice the user gets a support runner they can steer into the zone and RUCK with. PICK UP then hands control to the 9 cleanly. It feels purposeful but a little indirect: control lands on a "spare" player for about a second and then jumps to the 9. An option to keep the camera on the ball may feel smoother.
- **Defending:** auto-switch plus hysteresis no longer flickers between two equidistant defenders. When the tackler goes down, control switches at once to the next defender, which feels right. SWITCH cycling by distance works.
- Tackles resolve fast (0.15 s to contact), and the grounded poses read clearly. The procedurally rotated sprites are serviceable stand-ins; the artist brief in `sprite-spec.md` covers replacement.
- **Behaviour change:** player separation now applies only between teammates and ignores grounded and bound players. With separation between opponents, a chasing defender could never close inside the tackle radius. Bound players also no longer push the 9 away from the ball.
- **What I would tune next:**
  - Head-on tackles at 60/60 (p 0.80) feel slightly generous; try a 0.65 base.
  - The sidestep window feels tight for low-agility players (6 ticks); try 0.12–0.32 s.
  - The CPU pickup upper bound of 2.0 s makes CPU rucks slow; try 0.5–1.4 s.
  - Revisit tackle reach once real AI exists.

### Breakdown design notes (`BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED`)

I measured 60 seeded breakdowns per setting. Each had a scripted tackle, the 9 about 6 m away, defenders running in from 14 m, and one more defender than attackers.

| Flag | CPU attack retains | User attack retains (PICK UP within 0.5 s) | Mean breakdown length |
|---|---:|---:|---:|
| `false` (default) | 60/60 | 60/60 | 2.2 s / 1.2 s |
| `true` | 36/60 | 59/60 | 2.5 s / 1.2 s |

- **`false`:** the first event wins, and the 9 nearly always gets there before 1.5 s of continuous outnumbering. Turnovers only happen when the 9 is late, far away, or unavailable. It is forgiving and quick, but the turnover rule rarely matters.
- **`true`:** a pickup is blocked whenever N_def > N_att. Committing defenders really contests CPU rucks (about 40% turnovers). An attentive user still wins by picking up before defenders bind, or by matching numbers with RUCK. This gives the RUCK button a purpose.
- **Recommendation:** `true` for gameplay depth, possibly together with a shorter CPU pickup delay so CPU rucks are not overly fragile. I have not changed the default; it is your decision.

### M4 PRD ambiguities and open questions

1. **PRD 7.3 `TACKLE_RESOLUTION ↔ BREAKDOWN`:** I implemented only `BREAKDOWN → OPEN_PLAY`. A breakdown always ends with possession resolved, and a second tackle can only follow open play. Confirm.
2. **`BRK-07` vs bound players:** the timeout only applies with no participants. If the user's 9 waits at the ball with bound players present and the user never presses PICK UP (and nobody outnumbers), the breakdown never ends. A soft lock is possible with an idle user. Options: an auto-pickup after N seconds for the user team, or applying `BRK_TIMEOUT_S` regardless of participants.
3. **`BRK-04` "nearest defending participant":** I used the nearest **bound** defender to the ball. If none are bound (impossible for a turnover), there would be no picker.
4. **`TKL-10` channel length** is not specified. I used 5 m behind the ball plus 0.6 m in front, so the placement offset is covered.
5. **`TKL-01` timing:** TACKLE outside 1.2 m is buffered for 0.3 s instead of lunging at air. Confirm, or ask for a "lunge and miss" behaviour.
6. **A dead ball during a lunge or breakdown** is a whistle event owned by M5; M4 leaves it unresolved.
7. **REC-02 generalization:** the 10 recovers whenever the 9 is unavailable for any reason (grounded, injured, or the tackler), not only when the 9 was the tackled player. This is my reading of REC-02.
8. The end of **M5** is the next native-build integration checkpoint (`DEV-12`). **Do not start M5 until the human confirms M4.**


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
