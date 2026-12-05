# Prompt: Milestone M4 (Tackle, Breakdown, and Ball Recovery)

> Paste everything below the line into your coding agent **after M3b is complete and you have confirmed it**. This milestone implements the core mechanic of the game.

---

You are continuing work on **Retro Rugby Cup**. Source of truth: `PRD.md`. Working rules: `AGENTS.md`. Re-read PRD Sections 4.6, 6.2 (ATT-02), **7.11 (all of Tackles, breakdown, and ball recovery)**, 7.6 (CTL-01), 7.3 (state machine, only the `OPEN_PLAY`, `TACKLE_RESOLUTION`, `BREAKDOWN` states), 7.12 (INF-03 and INF-05 for context only), 8, 13, and 15 (M4), plus the **Orientation and coordinates** section of `AGENTS.md`. Review the M2/M3 outputs: player entity and states, `PassingSystem`, `Ball`, pickup logic, the scenario format, `MatchRng`, and `constants.gd`.

## Goal

Complete **M4**: tackles that put the **tackler and tackled player on the ground until the ball is recovered**, the **breakdown** (zone, bound players, `N_att`/`N_def`), **ball recovery** by the 9 (or the 10 if the 9 was tackled, or the nearest standing teammate), the **1.5 s turnover rule** with its reset, rolling away mechanics, evade (sidestep and fend), and the first slice of the match state machine. **No infractions or penalties, injuries, stats persistence, scrums, lineouts, kickoff restarts, or real AI.**

This milestone is **desktop-only** (PRD DEV-12/DEV-14). Do **not** run any native or EAS build.

## Design decisions to follow

- **Determinism:** all timers run in **fixed-timestep ticks (60 Hz)**. `TURNOVER_HOLD_S = 1.5` is exactly **90 ticks**: the turnover fires when the condition has held for 90 consecutive ticks and resets to 0 the instant `N_def <= N_att`. Test both boundaries (89 vs 90).
- **Rule distances are in meters** via the axis helpers (the breakdown zone radius, tackle radius, pickup radius are ellipses on screen by design).
- **Ball recovery rule (REC-01/02):** the **9 of the team in possession** recovers. If the tackled player **is** the 9, the **10** recovers. If the 10 is also unavailable (grounded, injured, bound in the ruck, or the tackler), the **nearest standing, unbound teammate** recovers. The 9 never auto-joins the ruck.
- **Recovery vs. outnumbered (ambiguity in BRK-04/05):** implement a constant `BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED`, **default `false`**: recovery is allowed any time after `BRK_MIN_S` (0.6 s), and whichever happens first, the pickup or the 1.5 s turnover, wins. Make the alternative (`true`: pickup blocked while `N_def > N_att`) testable. Report which plays better so the human can decide.
- **Control after a tackle `[ASSUMPTION; report how it feels]`:** when the user's team is attacking and the carrier is tackled, control moves to the **nearest standing, unbound teammate that is not the recoverer** (so the 9 is AI-driven to the ball and the user can press `PICK UP`). When the user's team is defending, control auto-switches to the **defender nearest the ball carrier** (CTL-01), with manual `SWITCH` and hysteresis so it does not flicker.
- **Starting values** (all in `constants.gd`, tunable): `TACKLE_RADIUS_M ≈ 1.2`, `TACKLE_DURATION_S ≈ 0.35` (contact at ≈ 0.15 s), `TACKLER_STUMBLE_S = 0.8`, `GET_UP_S = 0.8`, `BREAKDOWN_RADIUS_M = 3`, `BRK_MIN_S = 0.6`, `BRK_TIMEOUT_S = 6`, `ROLL_AWAY_S = 1.5`, `RUCK_CHANNEL_W_M = 2`, CPU 9 pickup delay uniform in `[0.5, 2.0]` s, `BALL_PLACEMENT_OFFSET_M` (the ball is placed on the ground at the tackled player, slightly toward the attackers' own side so the 9 can reach it).
- **Randomness:** tackle outcomes, evade outcomes, the CPU pickup delay, and nearest-ties use the seeded `MatchRng`.

## Tasks

Do these in order, one PR (or commit group) per task, referencing requirement IDs.

### 1. Player ground and bound states
- Add real states to the player: `GROUNDED_TACKLED`, `GROUNDED_TACKLER`, `GROUNDED_ROLLED` (rolled away), `RUCK_BOUND`, `TACKLING` (lunge), `STUMBLING`, `GETTING_UP`, plus the existing standing states. Replace the M3a placeholder flags (grounded/injured) with these.
- Grounded and bound players **cannot move, tackle, pass, kick, or pick up**; they are excluded from passing candidates and pickup (verify M3a behavior with real states). Grounded players do not block movement (no separation force).
- Stamina costs (ATT-02): tackling, being tackled, and rucking drain stamina (constants).

### 2. `TackleSystem` (pure model + scene integration)
- **TKL-01:** an attempt starts when a standing defender within `TACKLE_RADIUS_M` of the carrier performs a tackle. The user's tackle is the contextual **C: TACKLE** button; **user defenders also auto-tackle at very short range** (small constant). A lunge animation plays; the outcome is decided at the contact frame.
- **TKL-02 success model:** `f(tackler.tackling, tackler.strength, carrier.strength, carrier.agility, carrier.speed, approach angle, number of tacklers)` using stamina-adjusted attributes. Front-on is easier than side or rear; more tacklers help; a faster, more agile, stronger carrier is harder. Seeded RNG. Output probability clamped to a sane range. Document the formula in `docs/PROGRESS.md`.
- **TKL-03 evade:** the **D: EVADE** button. **Sidestep:** a joystick flick perpendicular to the defender during a timing window before contact; the window width scales with `agility`. **Fend/hand-off:** when a defender is in front within a short range, a `strength` contest (carrier strength vs. tackler `strength`/`tackling`). A successful evade avoids the tackle; **the failed tackler stumbles for `TACKLER_STUMBLE_S`**.
- **TKL-04 on a successful tackle:** the tackled player and the tackler go to the ground and **remain on the ground until the ball is recovered**. The ball is placed on the ground at the tackled player (`ON_GROUND_AT_BREAKDOWN`, offset per the design decision).
- **TKL-05:** record the **breakdown point `BP`** (x, y).
- **TKL-06:** every tackle emits a `collision` event with the data M7's injury check needs (both players, relative velocity vectors, the dot product of their headings, the `strength` difference). **Do not implement injuries.** Also emit `fumble_check_requested` data for INF-05; **do not implement fumbles or knock-ons.**
- Emit stats-ready signals only (no persistence): `tackle_made`, `tackle_missed`, `evade_succeeded`.

### 3. Rolling away (TKL-10, TKL-11)
- For `ROLL_AWAY_S = 1.5` after a tackle, the grounded **tackler** may **roll away**: the contextual **ROLL AWAY** input (slot C) moves the tackler out of the **ruck channel** (a strip `RUCK_CHANNEL_W_M` wide extending from the ball toward the **attacking team's own try line**, along x, i.e., the scrum-half's approach lane) by moving laterally (y) while staying grounded (`grounded_ruck` state).
- Setting `assistedRollAway` (default **on**) rolls the user's tackler automatically. **AI/dev tacklers roll away automatically**, failing with a probability by difficulty (hard 2%, normal 6%, easy 12%).
- Expose `is_in_ruck_channel(player)` and draw the channel in the dev overlay. **Do not implement the penalty** (INF-03 is M6); just keep the data (who was still in the channel at 1.5 s).

### 4. Breakdown (BRK-01 to BRK-08)
- **BRK-01:** the breakdown zone is a circle of `BREAKDOWN_RADIUS_M = 3` m (an ellipse in px via the axis helpers) around `BP`.
- **BRK-02 joining:** a standing, unbound, ungrounded player in the zone can **join** by pressing **RUCK** (the contextual C button for the user; for the dev AI, a configurable joiner script). Joined players enter `RUCK_BOUND` (`ruck_bind` animation) and cannot move or tackle until resolution. Add an **`OffsideGate` interface** that M6 will implement; for now it always allows joining (no penalties).
- **BRK-03 counts:** `N_att` and `N_def` count **bound** players in the zone per team; **the grounded tackled player and tackler do not count**.
- **BRK-04 turnover:** if `N_def > N_att` continuously for `TURNOVER_HOLD_S` (90 ticks), the breakdown is a **turnover**: possession switches; the **nearest defending bound participant** picks up the ball; all bound players release; the tackled player and tackler get up (`GET_UP_S`); play resumes with the new possession. If `N_def <= N_att` at any instant, the timer resets to 0.
- **BRK-05:** recovery proceeds after `BRK_MIN_S`; see the design decision about the outnumbered case.
- **BRK-06:** a debug HUD shows `N_att`, `N_def`, the timer, and the recoverer; in release builds show a **subtle bar over the breakdown** with the turnover timer (draw it in the world layer above the ruck area, using pixel-art style, and keep it unobtrusive).
- **BRK-07:** if neither team has bound players and the ball is not picked up for `BRK_TIMEOUT_S = 6`, the nearest players of each team auto-contest and the nearest recovers.
- **BRK-08:** emit `ruck_resolved(attacking_team, retained: bool)` and `turnover_won(team)` for M8 stats (no persistence).

### 5. Ball recovery (REC-01 to REC-04)
- A `RecoverySystem` picks the recoverer per the design decision, and drives that player to `BP` (a simple go-to with arrival slack; the 9 stays unbound).
- **User team:** when the recoverer is within `PICKUP_RADIUS_M` of the ball and `BRK_MIN_S` has elapsed, the **PICK UP** button (slot C) becomes active. Pressing it makes the recoverer pick up the ball **and switches user control to that player**. **CPU team:** the recoverer picks up a random `0.5 to 2.0 s` after arriving.
- **REC-03:** on recovery, the tackled player and tackler **get up** (`GET_UP_S`), bound players release, state returns to `OPEN_PLAY`, and the recoverer is now the carrier.
- **REC-04:** if the turnover fires first, recovery is cancelled and the turnover resolves (Task 4).
- Edge cases: the recoverer becomes unavailable mid-run (grounded, bound): re-pick per the priority list.

### 6. Minimal match state machine
- Create `MatchStateMachine.gd` with **only** `OPEN_PLAY`, `TACKLE_RESOLUTION`, and `BREAKDOWN` plus the transitions between them (PRD 7.3), designed to be extended in M5. Every transition has a unit test. State transitions emit signals (`state_changed`).
- Possession (`team_in_possession`) and `attackDir` per team are owned by `MatchController`; possession flips on turnover and on interceptions from M3a.

### 7. Defending controls
- When the user's team does not have the ball: control auto-switches to the defender nearest the carrier (with hysteresis), and **D** is **SWITCH** (manual switch to the nearest defender to the carrier; repeated presses cycle). **C** is **TACKLE** when the carrier is within a reasonable range, and **RUCK** when a standing player is inside the breakdown zone.
- Sprites: extend the generator and `docs/sprite-spec.md` with `tackle` (lunge, 3 frames), `fall_tackled` (4), `fall_tackler` (4), `grounded_ruck` (2), `get_up` (3), `ruck_bind` (2), `fend` (2), `sidestep` (3), each with 5 authored directions plus mirror, matching the existing style and palette indices. Grounded sprites keep the Y-sort at the feet/body base.

### 8. Dev tools and scenarios (PRD DEV-04/05)
- Add **Breakdown Test** to `DevMain`: a carrier, defenders, and a support cast, with controls to set `N_att` and `N_def` joiner counts and arrival delays, difficulty, attack direction, and the `BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED` flag. Include **temporary, clearly marked** `DevDefenderBehavior` (defenders chase and tackle the carrier with a reaction delay) and `DevBreakdownJoiner` scripts. They are throwaway; M7 replaces them.
- Dev overlay additions: state name and sub-state, `BP`, the breakdown ellipse, the ruck channel, bound/grounded flags, `N_att`, `N_def`, the turnover timer in ticks and seconds, the `BRK_MIN_S` timer, the chosen recoverer and why, the CPU pickup delay roll, tackle success probability and roll, evade windows.
- Add at least **25 scenarios** under `godot/tests/scenarios/breakdown/` (JSON: positions, attributes, attack direction, difficulty, joiner schedule, scripted inputs, seed, expected outcome and timing in ticks), runnable visually from the `Scenarios` menu **and** headlessly by GUT.

### 9. Tests (GUT, headless)
- **Tackle success model:** probability rises with tackler `tackling`/`strength`, falls with carrier `strength`/`agility`/`speed`; front-on beats side and rear; more tacklers raise it; always within the clamped range; deterministic per seed.
- **On success:** both players grounded; they stay grounded until recovery or turnover; ball placed at the tackled player with the offset; `BP` recorded; grounded players are excluded from passing candidates, pickup, and counts.
- **Evade:** a sidestep within the (agility-scaled) window succeeds and outside it fails; fend resolves by the strength contest; a failed tackler stumbles for `TACKLER_STUMBLE_S` and cannot tackle meanwhile.
- **Recovery priority:** (a) the 9 recovers; (b) the tackled player is the 9, so the 10 recovers; (c) the 10 is also unavailable, so the nearest standing unbound teammate recovers; (d) the recoverer becomes unavailable mid-run, so re-pick. All for **both attack directions**.
- **PICK UP flow:** the button is inactive before `BRK_MIN_S` and out of range; pressing it picks up the ball and switches control to the recoverer; the CPU pickup delay stays within `[0.5, 2.0]` s and is deterministic per seed.
- **Counts and zone:** only bound players inside the zone count; grounded tackled player and tackler never count; the zone is an ellipse in px (a player 2.9 m away along y is inside, 3.1 m along x is outside, using the axis helpers).
- **Turnover boundary:** `N_def > N_att` for **89 ticks does not** turn over, **90 ticks does**; **a dip to `N_def <= N_att` at 1.4 s (84 ticks) resets the timer**, and a new 90-tick run is then required; fluctuating counts never accumulate across a reset.
- **Turnover resolution:** possession flips; the nearest defending bound participant becomes the carrier; all bound players release; tackled player and tackler get up; control switches correctly for both user-attacking and user-defending cases.
- **Outnumbered recovery:** with the flag `false`, a pickup at tick 60 while outnumbered succeeds (first-to-happen wins); with the flag `true`, the same pickup is blocked and the turnover fires at tick 90.
- **`BRK_MIN_S`:** pickup is impossible before 36 ticks and possible after.
- **Timeout (BRK-07):** after `BRK_TIMEOUT_S` with no bound players and no pickup, the nearest players auto-contest and the nearest recovers.
- **Rolling away:** the manual input and `assistedRollAway` move the tackler out of the channel within `ROLL_AWAY_S`; AI failure rates by difficulty are honored statistically over many seeded runs; `is_in_ruck_channel` is correct for both attack directions; data for M6 is recorded.
- **State machine:** every transition among `OPEN_PLAY`, `TACKLE_RESOLUTION`, `BREAKDOWN` is covered, including invalid transitions being rejected.
- **Collision/stat events:** the `collision`, `tackle_made`, `tackle_missed`, `ruck_resolved`, and `turnover_won` signals fire with correct payloads.
- **Control:** after a tackle, control moves per the design decision; defenders auto-switch with hysteresis; `SWITCH` cycles.
- **Determinism:** the same seed and the same recorded input reproduce identical results across two runs; a **200-sequence seeded soak** of random tackles, joins, and recoveries never reaches a state that lasts more than 15 seconds without a valid transition.
- **Regression:** all M1, M2, M2.1, M3a, and M3b tests pass.

### 10. Documentation
- Update `docs/PROGRESS.md` (M4 requirement IDs covered, constants added, the tackle formula, the control-after-tackle assumption, feel notes).
- Add `docs/m4-visual-checklist.md` with desktop screenshots in `docs/screenshots/m4/`: a tackle in progress, both players grounded with the ball placed, the breakdown ellipse and ruck channel overlay, bound players with `N_att`/`N_def` counts, the turnover timer bar at about 1.0 s, a turnover resolving, the 9 recovering with the PICK UP button, the 10 recovering when the 9 is tackled, sidestep and fend, and the roll-away.
- Add a short **"Breakdown design notes"** to `docs/PROGRESS.md` saying how the outnumbered-recovery flag plays in each setting.

## Constraints
- Follow `AGENTS.md`: constants only, typed GDScript, seeded RNG only, fixed-timestep ticks, small PRs, requirement IDs in commits.
- **No infractions or penalties** (offside, not rolling away, knock-on, advantage), **no injuries** (data only), **no stats persistence** (signals only), **no scrums, lineouts, kickoffs/restarts, scoring, or real AI.** Do not build anything from PRD 7.17 or the Non-Goals.
- Tackle, breakdown, and recovery logic live in scene-independent systems; in-match rules stay in Godot.
- Original art only. **No native build, no EAS build.**

## Exit criteria (all must be true)
- `godot --path godot` → **Breakdown Test**: a carrier is tackled; both players stay down; the ball sits at the breakdown; the 9 runs in and, for the user's team, the **PICK UP** button picks up the ball and switches control, or, for the CPU, picks up after 0.5 to 2.0 s; both players get up and play continues.
- With the 9 tackled, the 10 recovers; with the 10 also unavailable, the nearest standing teammate recovers.
- Defenders outnumbering attackers for 1.5 s continuously cause a turnover; the timer visibly resets when the condition breaks; bound players, counts, and the timer bar are visible.
- Evade (sidestep and fend), tackler stumble, rolling away (manual and assisted), and defending control (auto-switch, `SWITCH`, `TACKLE`, `RUCK`) all work.
- 25+ scenarios run visually and headlessly; every test in Task 9 passes (including the 89/90-tick boundary and the 200-sequence soak); CI is green.
- `docs/m4-visual-checklist.md` and `docs/PROGRESS.md` are complete.

## When you finish, report
1. What you built (by task number) and requirement IDs covered.
2. The exact commands to run Breakdown Test, the scenarios, and the tests.
3. Final constants (tackle formula and values, evade windows, stumble/get-up times, breakdown values, stamina costs) and how tackles and breakdowns feel. Say what you would tune.
4. How `BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED = false` versus `true` plays, with a recommendation.
5. How the control-after-tackle assumption feels.
6. Anything in PRD 7.11 that was ambiguous or hard to implement as written.
7. Open questions. **Do not start M5 until I confirm.** Note that **the end of M5 is the next native-build integration checkpoint** (PRD DEV-12).
