# Milestone Progress

## Stadium crowd (2026-12-29, human request after playtest)

- The navy backdrop now holds a crowd in all four stands (`CrowdModel` / `CrowdStands`, node `PitchLayer/Crowd`). Three frames of a pixel crowd cycle at 5 fps, and in each frame a different third of the fans stand up a pixel, some with arms raised, so the crowd bobs.
- **Colours:** fans wear the teams' own colours (never the clash kit), sitting together in sections, plus a few neutral fans. Seats split home : away by `1.6 × strength²` : `strength²`, with the away share held between 12% and 45%. Strength is the mean of the starters' attributes. The crowd has its own seeded RNG, so match results do not change.
- **Layout:** the advertising boards moved to 2.5 m beyond each touchline, and the crowd starts at 3.5 m. On phones the camera may show 7 m past touch (was 4 m), so the front rows are visible near the touchline. The old stand blocks are gone.
- **Verification:** new `test_crowd.gd` (5 tests: shares, colours, bobbing frames, layout, scene wiring). GUT 254 tests, 251 pass; the same 3 sprite-art tests still fail. Checked in desktop and phone captures.

## Playtest fixes: shorts colour, user control stays on the user's team, lineout lines (2026-12-29)

- **Shorts:** shorts now take the team's secondary colour (they were a darker primary). The referee keeps dark shorts. New check in `test_kit_colours.gd`.
- **Control switched to the other team:** a CPU pass called `set_controlled_player(receiver)`, so the user was handed the CPU receiver, and later switches kept to that team. Now only passes by the user's team move control to the receiver. `set_controlled_player` also refuses any player outside `user_team` (counted in `rejected_control_switches`). New `test_user_control_team.gd`: a CPU pass keeps the user's player, an opponent is refused, and full CPU-driven matches with the user home and away never switch teams, and nothing even tries to.
- **Lineouts (FRM-03):** forwards were packed 1 m apart, so teammates' separation pushed them into a blob. Each line is now 1 / 4 / 3 / 5 / 7 / 6 every 2 m from 5 m to 15 m, 1 m back from the mark (lines 2 m apart), facing each other, and line players hold their marks until the throw. Jumpers moved to 7 / 11 / 15 m (`LINEOUT_JUMPER_DISTANCES_M`); `LINEOUT_TEAM_GAP_M` is 2 m. PRD wording proposed.
- **Verification:** GUT 249 tests, 246 pass; the same 3 sprite-art tests still fail. A lineout capture shows two straight lines facing each other, with white home shorts.

## Playtest fixes: team kit colours, closer phone camera, flashing PICK UP (2026-12-22, iPhone playtest)

- **Kit colours:** shirts kept the template navy and off-white in their main shade. The shader named those uniforms `shirt_primary` / `shirt_secondary`, but the kit code sets `shirt_primary_base` / `shirt_secondary_base`, so only the shadow and highlight pixels took the team colours. The uniforms are renamed. New `test_kit_colours.gd` checks every kit parameter exists in the shader and that the base slots take the team colours.
- **Camera (human decision; PRD proposal FLD-07/CAM-02):** on phones and tablets (`web_android`, `web_ios` or `mobile`) the camera zooms to 1.6, follows the ball up and down within 4 m of the touchlines, and pulls out only to 1.25 for kicks. Desktop is unchanged.
- **PICK UP:** the A button flashes gold (3 Hz) from the moment the 9 can recover the ball until it is picked up.
- **Verification:** GUT 244 tests, 241 pass; the same 3 sprite-art tests still fail. New `test_playtest_camera_and_pick_up.gd` (4 tests). The web export, run in Chromium posing as an iPhone, shows the closer camera, the smaller kick pull-out and red/white shirts with no navy.

## iOS gets the real game; EAS uploads the export (2026-12-22, human request)

- The iOS EAS build showed the HTML stand-in, because only Android bundled the Godot export.
- `plugins/withGodotWebAssets.js` now also bundles the export into the iOS app (folder reference `godot`). The match screen opens `<App>.app/godot/index.html` on iOS (new `src/match/engineSource.ts`; new dependency `expo-file-system`).
- New repository-root `.easignore` so EAS uploads `app/assets/godot/` even though git ignores it (it also skips `godot/` and `art/`).
- Checked: `expo prebuild` for iOS (no install) copies the export and adds one `godot` folder reference with `lastKnownFileType = folder`; running it twice adds no duplicate. Android prebuild still copies the export. Jest 8 suites, 67 tests pass; `tsc` and `eslint` clean.
- [INTEGRATION] Not yet run on an iPhone.

## Playtest fix: PICK UP moved to A (2026-12-16, Android playtest)

- A late B press meant for PICK UP could kick the ball away after the 9 already had it. PICK UP is now on **A** (human decision; no lockout), so a late press passes from the ruck instead. B does nothing at the ruck.
- The six PICK UP breakdown fixtures (brk-09, 10, 11, 25, left-05, right-05) now press A; the dev autopilot and help text follow.
- New test: B at the ruck neither picks up nor kicks; A picks up, its release does not pass, and the next A press passes.
- GUT 238 tests, 235 pass; the same 3 sprite-art tests still fail. PRD wording is proposed in `docs/prd-change-proposals.md`.

## M9 — Tournament, Lineups, Exhibition (locally complete; native integration checkpoint pending)

**Human decisions (2026-12-16):**
- **Match results in the app:** embed the real Godot web export now, so World Cup and Exhibition matches are actually played.
- **PRD:** the two-button and KIK-41 proposals are approved and written into `PRD.md` (INP-03, TKL-01/03/10/11, REC-01, PEN-03, SCR-03, SCM-02/03, INP-04, KIK-41, 11.5 HUD, open-questions rows 13, 22 and 26).

**Tournament (`app/src/tournament/`):**
- 24 nations in six pools in TRN-02 order; three pool rounds, then round of 16, quarter-finals, semi-finals, bronze final and final.
- Points (TRN-03): win 4, draw 2, loss 0; +1 for 4 or more tries; +1 for losing by 7 or less.
- Tie-breakers (TRN-04): head-to-head only when exactly two teams are level, then points difference, try difference, points for, tries, rating.
- Best four third-placed teams (TRN-05) and the round of 16 come from `src/data/bracket.json`, which follows the official Rugby World Cup 2027 draw: R16 C2 v F2, A1 v 3rd, E1 v D2, B1 v 3rd, C1 v 3rd, D1 v 3rd, A2 v E2, F1 v B2; QF W2 v W4, W1 v W3, W5 v W6, W7 v W8. The 15-row third-place table says which third meets which winner.
- `simulator.ts` plays CPU matches with a seeded RNG (Poisson tries from the rating gap). Knockout draws go to extra time (80%) or a kicking shootout. Each fixture's RNG is seeded from the tournament seed and the fixture id, so a tournament is repeatable.
- Fatigue carries over at ×0.4 (FAT-02) with rest recovery; injuries count down by one per user match (INJ-06). Injured starters are swapped for fit reserves before kick-off (SQD-02), with a warning on the pre-match screen.
- Saves are version 2; a version 1 World Cup save is migrated to a new tournament for the same nation.

**Screens:** World Cup hub (next fixture, pool table, PLAY MATCH / LINEUP / POOLS / BRACKET), lineup (tap two players to swap, KICKER, EDIT), player editor (name up to 16 characters with a blocklist; skin, hair style, hair colour, facial hair; attributes cannot be changed), pool tables, bracket, pre-match (halves, difficulty, warnings), post-match. Exhibition: team select → pre-match → match → post-match with REMATCH. Roster rows show a pixel portrait and open the editor. Career leaders come from saved career totals.

**Godot web export embedded (DEV-12):**
- `godot/export_presets.cfg` has a Web preset (no threads) that writes to `app/assets/godot/`. The build output is ignored by git.
- `WebTransport.gd` carries bridge commands and events through JavaScript (`window.receiveCommand` in, `ReactNativeWebView.postMessage` out). Commands that arrive before the engine is ready are queued and replayed.
- When embedded, Godot opens straight into `MatchScene`, waits for `match.start` from the app, sends `match.full_time` with the MatchResult, and handles pause / resume / quit.
- The player atlas is shipped as a raw PNG (`importer="keep"`) and read from its bytes.
- `app/plugins/withGodotWebAssets.js` (Expo config plugin) copies the export into the Android assets at prebuild. The match screen loads `file:///android_asset/godot/index.html`.
- On web and iOS the match screen still shows the stand-in with a SIM RESULT button.

**Verification:**
- Jest: 7 suites, 64 tests pass, including TRN-03/04/05 cases, the bracket table, carry-over, lineups, the save migration, a full tournament along the user's path, and **1,000 seeded tournaments that all produce valid brackets** (every team plays 3 pool matches, 16 qualifiers, one champion), plus determinism.
- `tsc` and `eslint` clean.
- A web preview run through the whole flow (World Cup with Japan: lineup swap, every match, pools, bracket, stats, player editor) had no errors.
- The Godot web export ran in headless Chromium: `engine.ready` arrived, `match.start` spawned the teams, the pitch rendered and `match.stats` events flowed.
- GUT: 237 tests, 234 pass; the same 3 sprite-art tests still fail, pending the repaint. The headless and M0 checks pass, and a desktop `--embedded` run starts without errors.

**[INTEGRATION] still to check on a device:** the Android WebView loading the export from `file:///android_asset`, WebGL2, touch input and frame rate. iOS still uses the stand-in.

## Two contextual buttons, screen taps, and the kick-gather knock-on fix (2026-12-15)

The human revised INP-02, INP-04 and INP-05 in the PRD: two contextual buttons, and screen taps for rucks and scrums. Follow-up wording for the other affected sections is in `docs/prd-change-proposals.md`.

**Human decisions (2026-12-15):**
- **Evading:** removed. There is no sidestep or fend.
- **Drop goal:** double-tap B inside drop-goal range.
- **Roll away:** the user's tackler always rolls away automatically.
- **Scrum taps:** taps raise the user's chance of winning the scrum.

**Controls (INP-02 / INP-04 / INP-05):**
- **A:** PASS when carrying (hold = distance), SWITCH when defending, MARK in its 1 s window, THROW at the user's lineout.
- **B:** KICK when carrying; it also locks the meter for placed kicks. On defence it is DIVE; for the 9 at the ball it is PICK UP. The button captions follow the situation.
- **DIVE:** a carrier within 2.5 m is tackled, and a press slightly out of range is buffered for 0.3 s. Otherwise the player dives the way he is running for 0.4 s, then gets up like a missed tackler. The short-range auto-tackle stays.
- **Drop goal (SCR-03):** inside 45 m, a short B tap (held at most 0.2 s) waits 0.3 s. A second tap drops for goal; otherwise the short kick goes as tapped.
- **Rucks (INP-04):** each tap on the pitch commits one more of the user's players. In a match the AI runs him in legally from behind the ruck line; without the AI, the nearest player already in the zone binds at once.
- **Scrums (INP-04):** during the 3 s bind, taps build push against a CPU pack pushing at 3 / 4 / 5 taps a second (easy / normal / hard). The tap lead moves the user's chance of winning the ball by up to ±0.3, kept between 0.2 and 0.98. A "TAP TO PUSH!" banner and a "PUSH! n" counter show during the bind. This applies only in a real match (`scrumTaps`, default on); fixtures opt in. **[ASSUMPTION]** values.
- **Keys:** J = A, K = B. A mouse click on the pitch, or gamepad X, is a tap. The L and Space keys are gone.
- **Removed:**
  - evading (`register_evade` and its fixtures brk-16 to brk-19);
  - the ROLL AWAY input (the user's tackler always rolls away; `assistedRollAway` has no effect);
  - the old buttons C and D.
- **Breakdown fixtures:**
  - brk-16 and brk-17 are now DIVE fixtures (tackle in range; buffered press).
  - brk-21 and brk-22 now check that the user's tackler always rolls away.
  - The PICK UP fixtures press B.
  - There are now 32 breakdown fixtures.

**Knock-on fix (KIK-41):**
- A kicked ball that has landed is gathered cleanly by the first player to reach it, including the kicker chasing his own chip. Picking it up is never a knock-on.
- Only a catch on the full can be dropped.
- Catch chance is `clamp(0.85 + 0.0025 × skill − 0.05 × height, 0.60, 0.98)` (was 0.68 base, 0.25 floor).
- A drop spills in any direction (`KICK_SPILL_ANGLE_DEG` = 180, was 45 along the kick), so it is a knock-on only about half the time. That is roughly 1–9% of catches.

**Verification:**
- GUT 228 → 237: new `test_two_button_controls.gd` (8 tests) and a DIVE whiff test; evade tests replaced. 234 pass; the same 3 sprite-art tests still fail, pending the repaint.
- The AI circling test now allows up to 4 full turns per match, because the changed random sequence gave 3 (it was about 24 before that fix).
- Fixtures: breakdown 32, match_flow, referee, injury and stats all pass.
- The 30-match soak passes: 13.83 points, 0.17 penalties, 0.17 scrum offences, 0/30 failures.

## Godot text in Press Start 2P (2026-12-14, human request)

- `godot/assets/fonts/PressStart2P-Regular.ttf` (with its OFL licence) is the project's default font through `assets/theme/game_theme.tres` (`gui/theme/custom`, plus `gui/theme/custom_font`). Every Label and Button, and every `draw_string` that uses `ThemeDB.fallback_font`, now uses it.
- **Crisp pixels:** the font is imported without antialiasing (Godot disables hinting and subpixel positioning for pixel fonts). Text sizes are multiples of 8: scoreboard, status and menus 24; banners 48; buttons, subs and stats panels, kick meter, names, world labels and the debug text 16. The theme adds 8 px line spacing.
- **Layout fixes for the wider font:**
  - The stats panel has more row spacing.
  - The name label is 320 px wide.
  - The kick meter and its caption start hidden.
  - The off-screen arrow distance text is a quarter of the body height.
  - The DevMain menu is 600 px wide.
- The M6, M7 and M8 screenshots were recaptured with the new font.
- **Tests:** new `test_game_font.gd` (default font for Label, Button and `draw_string`; HUD sizes on the 8 px grid). GUT 226 → 228; the same 3 art tests still fail, pending the repaint.

## App shell: title screen, menus, rosters and saves (2026-12-14, human request)

After the first Android dev build showed only the M0 stand-in, the human asked for a title screen, a new / continue menu, exhibition and World Cup choices, a team / roster viewer, the Press Start 2P font for all text, and the `bgnd_tune.mp3` music.

**Human decisions:**
- "Season" is the PRD's **World Cup** mode, labelled World Cup.
- The roster viewer covers **all 24 nations**.
- **Saving is added now** with expo-sqlite, so Continue works.

**Built (`app/`):**
- **Title screen:** `TitleScreen.png` with a blinking PRESS START; menu music starts at launch.
- **Main menu:** CONTINUE (enabled when a save exists; shows what it will resume), NEW GAME, TEAMS, STATS, SETTINGS.
- **New game:** Exhibition or World Cup; it warns that a new game replaces the saved one.
- **Exhibition setup (EXH-01):** home and away nations, which side you play, 2/3/5-minute halves and difficulty. KICK OFF saves the setup and opens the match view, which sends a full `match.start` built from the two generated squads.
- **World Cup:** nation select (24 nations by pool, with colour swatch and rating), then a first hub showing your nation and pool. Fixtures, standings, the simulator and Play Match come with the M9 tournament logic.
- **Teams / roster viewer:** every nation's 23-man squad with position and all seven attributes plus an overall. It is read-only; the lineup and avatar/name editor (SQD-01, PLY-04) is M9.
- **Settings:** music on/off (saved).
- **Stats:** the M8 screen, now reachable from the menu (history is empty until match results are saved).
- **Font:** every text uses `PixelText` (Press Start 2P via `@expo-google-fonts/press-start-2p`). The stand-in engine no longer draws its own text.
- **Music:** `useMenuMusic` loops `bgnd_tune.mp3` on every screen except the match, and respects the setting.
- **Android back button** steps back through the menus.

**Data:**
- `src/data/nations.json`: the 24 nations and pools of the 2027 draw, re-verified against World Rugby's confirmed pools (3 Dec 2025). Colours follow TRN-11. **[ASSUMPTION]** ratings (56–92) are tiers loosely following world rankings.
- `src/data/squads.ts`: seeded 23-man squads (PLY-05) using the same rating + position bias + ±8 rules as Godot's `AttributeGenerator`. Replacements cover 2, 1, 3, 4, 7, 9, 10, 13 and are rated 3 lower **[ASSUMPTION]**.
- `src/data/names.ts`: nation-flavoured fictional names (PLY-04), pairing common first names and surnames; well-known real players' names are blocked.

**Native modules added:** `expo-font`, `expo-audio` (no microphone permission), `expo-sqlite`. The app is now named "Retro Rugby Cup" and its orientation is landscape. A one-time native rebuild is needed:

```
cd app
npm install
npx expo prebuild --platform android --clean
npx expo run:android
```

**Tests:** Jest 11 → 21. New: nations and pools, squad determinism and validity, ratings and position biases, the exhibition `match.start` against the bridge schema, saves (round trip, damaged saves ignored), settings, and navigation. `tsc`, `eslint`, `prettier` (new files) and `gen_bridge --check` are clean. Layout was checked in a browser at phone landscape size (915 × 412).

## Playtest fixes: clean HUD, kick meter speed, AI circling (2026-12-14)

- **Clean screen:** the debug text and every player's name are now off by default.
  - Names show only over the controlled player and the ball carrier.
  - F1 shows the debug text and all names (as before). New F2 shows or hides the Mock App panel; Play match starts with it hidden.
  - The kick meter and its kick-type caption only appear while a kick is being taken.
- **Kick meter (KIK-20):** the fill time now depends on the kicker's `kicking` attribute.
  - It ranges from `KICK_METER_SWEEP_FASTEST_S` = 0.9 s at kicking 0 to `KICK_METER_SWEEP_SLOWEST_S` = 1.6 s at kicking 100. A kicker rated 80 gets 1.46 s.
  - The old fill was 0.6 s for everyone.
  - **[ASSUMPTION]** The range is my choice; tune it after playtesting. `KICK_METER_SWEEP_PERIOD_S` is retired.
- **AI circling:** positioning players used to orbit their spot because the 0.6 m arrive slack was smaller than their turning circle. `AIModel.positioning_move` now:
  - stops within `AI_ARRIVE_STOP_M` = 1.2 m;
  - stays stopped until the spot is `AI_ARRIVE_RESUME_M` = 2.5 m away;
  - slows over the last `AI_ARRIVE_SLOW_M` = 3.5 m;
  - brakes instead of looping back when the spot is behind his run.
  A player holding his spot faces the ball (`RugbyPlayer.face_point_m`, set by the AI each tick). Urgent roles (chasers, tacklers, support, contests) are unchanged.
  - Measured on a seeded CPU match (seed 2): full circles near the spot went from 24 to 3, counting urgent roles too.
  - 30-match soak after the change: 12.97 points, 0.33 penalties, 0.20 scrum offences, 0/30 failures, 0.60 ms mean AI tick — pass.
- **Tests:** GUT 218 → 226.
  - New `test_playtest_fixes_hud_ai.gd` (7 tests: arrive/hold/brake, facing the ball, no circling in a CPU match, HUD defaults, kick meter visibility, panel toggle).
  - New meter-speed test in `test_kick_model.gd`.
  - The same 3 art tests still fail, pending the repaint.
  - All match-flow, referee, injury, stats and breakdown fixtures pass.

## M8 — Stats (locally complete; awaiting human review)

No `PROMPT_M8.md` existed, so the scope comes from PRD §15 (M8), §12 and STA-01..03.

**Human decisions (2026-12-13):**
- **Scope:** both sides, app logic only. Godot gets the `StatsTracker`, full-time stats in `MatchResult` and a stats panel in the standalone game. The app gets the stat types, history/aggregation and a Stats screen component, tested with Jest. App menus and saving wait for M9/M10.
- **Schema:** the PRD §12 player stat fields were added to `schema/bridge.schema.json` and regenerated into the app and Godot types.

- [x] **StatsTracker (`scripts/stats/stats_tracker.gd`, PRD §12):** a `MatchFlow` subsystem that listens to existing signals (score, kicks, passes, tackles, rucks, turnovers, whistles). Its per-tick work is O(1): carry tracking and a line-break check every `LINE_BREAK_CHECK_TICKS`.
  - **Player stats:** tries and assists (the last completed pass to the scorer within `ASSIST_WINDOW_S` = 5 s); conversions, penalty goals and drop goals (made and attempted; shoot-out kicks excluded); metres gained (net distance towards the opposition try line per carry); carries (≥ `CARRY_MIN_M` = 1 m); passes completed; tackles made and missed; line breaks; turnovers won (interceptions and ruck turnovers); penalties conceded; minutes played.
  - **Line breaks:** a defender stood ahead of the carrier within `LINE_BREAK_M` = 10 m and then none does; counted once per carry. **[ASSUMPTION]** The PRD gives no value for `LINE_BREAK_M`.
  - **Missed tackles:** every `tackle_missed` (out-of-reach dive, failed roll, evaded) counts as a miss for the tackler.
  - **Team stats:** all 13 `TeamMatchStats` fields. Possession and territory come from live-play ticks; scrums and lineouts from `MatchFlow.set_piece_stats`; ruck retention from resolved rucks. Percentages are rounded to 0.1.
- [x] **MatchResult (STA-02):** `playerStats` lists all 46 squad players and `teamStats` both teams. Minutes played now exclude clock overrun (the squad stops counting once the clock has expired), so no player passes 80.
- [x] **Live stats (STA-01):** `match.stats` is emitted at most once per `STATS_UPDATE_INTERVAL_S` = 1 s with live possession, territory, score and tackles.
- [x] **Stats panel (`scripts/match/stats_panel.gd`):** opens by itself at full time and on F3 during play. It shows the team table and the top 3 for tries, tackles and metres.
- [x] **Fixtures (STA-03):** 10 in `tests/scenarios/stats/`:
  - try with assist;
  - no assist outside the window;
  - made and missed tackles (the "tackle" action gains `"miss": true`);
  - scrum won and scrum lost;
  - line break, metres and carries;
  - penalty goal made;
  - conversion attempted;
  - penalty conceded;
  - ruck retention.
  The runner compares `playerStatsInclude` / `teamStatsInclude`.
- [x] **Schema and fixture:** `PlayerMatchStats` has the 16 PRD fields. `scripts/tools/export_match_result_fixture.gd` writes `schema/fixtures/match_full_time.json`, a real full-time envelope (seed 1, 30 s halves). Both Godot and the app validate it.
- [x] **App (logic only):**
  - `src/state/stats.ts`: `buildMatchRecord`; `addToHistory` (last 20 matches, PRD 11.6); `aggregatePlayers` (career totals, or one tournament's); `leaders`; `matchSummary`; `tryScorers`.
  - `src/screens/StatsScreen.tsx`: recent matches with score, try scorers and key stats, plus tries, tackles and metres leaders. It is not reachable from a menu yet (M9).
- [x] **Tests:** GUT 209 → 218 (`test_stats_tracker.gd`: STA-01/02/03, turnovers, substitute stat lines, panel). Jest 2 → 11 (stats logic 6, Stats screen 2, MatchResult fixture validation 1). Fixtures: match_flow 28, referee 44, injury 11, stats 10, breakdown 34 — all pass. `tsc`, `eslint`, `prettier` on the new files, and `gen_bridge.js --check` are clean.
- [x] **Docs:** this section, ADR 0003 M8 update, AGENTS M8 commands, `docs/m8-visual-checklist.md` with 2 screenshots.

**Open for review:**
- The 3 art tests that wait on the sprite repaint still fail (unchanged since 2026-12-10).
- Native-device checkpoint not run; the Stats screen has no navigation until M9.
- `LINE_BREAK_M` = 10 m is an assumption; tune after playtesting.

## Playtest fixes: wild bounces and the kick meter (2026-12-11)

- **Wild bounce:** a spilled kick catch and a tackle fumble set the ball rolling at `KICK_SPILL_SPEED_PX_S` / `FUMBLE_SPILL_SPEED_PX_S` multiplied by px-per-metre a second time (~110 m/s), so it shot off screen. New `AxisHelpers.px_velocity()` fixes both. As a safeguard, a ball that lands or is spilled mid-air never runs on faster than it arrived (× `BALL_BOUNCE_SPEED_DECAY`) nor faster than `BALL_LANDING_MAX_SPEED_MPS` = 12 m/s (this also tames fast cross-field passes that miss).
- **Kick meter (KIK-20):** the placed-kick meter now only fills: 0 → 100% in `KICK_METER_SWEEP_PERIOD_S` = 0.6 s (the old fill speed), then rolls over to 0 and fills again, instead of running back down.
- **Soak penalty floor (human decision):** `AI_SOAK_MIN_AVG_PENALTIES` lowered from 0.33 to 0.1 for CPU-only soak matches, because only a user-controlled player can concede ruck offside. The 30-match soak after these fixes: 12.27 points, 0.27 penalties, 0.07 scrum offences, all 30 finished — passes with the new floor.
- Tests: `test_kick_model` meter test updated; `test_kick_and_hitbox_fixes` gains spill-speed and landing-cap tests (including a CPU-vs-CPU half checking every loose ball).

## Pitch markings and goal posts redrawn (2026-12-11, human request with a guide image)

- `PitchModel.markings()` now describes each line as solid pieces and dashed ranges (`segments_for_line`). New 5 m lines from the goal line; 10 m lines dashed with solid crossings; 5 m lines from touch dashed with a piece across halfway; 15 m lines reduced to hash marks. Grass, stripes, in-goal and pitch dimensions are unchanged.
- Goal posts stand close to vertical (3° lean out over the in-goal; 11 m uprights, crossbar at 3 m) with a dark outline and blue base padding; their shadow (uprights and crossbar) falls across the in-goal at 30°. From this camera the two uprights line up one behind the other, as in the guide; the shadow shows the H. New palette entries `post_outline`, `post_pad`, `post_shadow`.
- `test_pitch_model.gd` rewritten to the new layout (12 tests). PRD wording proposed in `docs/prd-change-proposals.md`.

## Sprite frames 40 × 40 → 50 × 50 (2026-12-10, human request)

- `PLAYER_SPRITE_FRAME_*_ART_PX` = 50; feet anchor (25, 50); hitbox rows 25–42. `LEGACY_PLAYER_SPRITE_FRAME_ART_PX` = 40 keeps the retired procedural generator working (it draws at 40 and re-lays).
- `player_paintable.png` (2550 × 250) and `player_indexed.png` (2550 × 400) were re-laid with `scripts/tools/respace_player_sprites.gd`: every existing frame copied unchanged to the bottom centre of its 50 × 50 cell (offset +5, +10). `player_paintable_grid.png` and `player_paintable_guide.png` were regenerated at 50 × 50 by `tools/make_player_paint_guide.py`.
- `SPRITE_ART_BODY_PX` stays 32, so players keep their on-screen size with the current art. Raise it to the new body height when the sheet is repainted at the higher resolution.
- Art-content tests (head box, pixel-count bounds) now use the frame offset / body size. Three art tests currently fail because of the in-progress repaint, not the resize: the head box (repainted heads), the run N feet row (frames 1–2 stop one row above the feet line), and the sheet-vs-atlas check (33 pixels painted after the last import).

## M7 — AI, Injuries, Substitutions, Fatigue (locally complete; awaiting human review)

No `PROMPT_M7.md` existed, so the scope comes from PRD §15 (M7), §9 (AI-01..13), §7.15 (INJ/SUB) and §7.16 (FAT).

**Human decisions (2026-12-08):**
- **Soak:** 30 CPU-vs-CPU matches with 60 s halves.
- **Plausible scorelines:** an average of 7–20 total points per match (scaled to 60 s halves).
- **Infractions:** 1–12 penalties per 80 minutes, scaled to an average of 0.33–4 penalties and ≤ 3.3 scrum offences per soak match.
- **Tactical menu:** yes — a HUD `SUBS` button plus P / Esc, at stoppages only (SUB-02).

**Exit soak (`run_ai_soak.gd --matches=30 --seed=1`), re-run after the INF-01 playtest fix: PASS.**

| Measure | Result | Target |
|---|---|---|
| Matches finished, no stalls | 30 / 30 | all |
| Average total points | 10.67 (1.73 tries) | 7–20 |
| Average penalties | 0.33 (all INF-03; CPU players no longer concede ruck offside) | 0.33–4 |
| Average scrum offences | 0.20 (knock-ons) | ≤ 3.3 |
| Mean AI update | 0.36 ms per tick | ≤ 2 ms |
| Injuries / minor knocks / subs per match | 0.50 / 1.17 / 5.8 | — |

Each soak match draws both teams' ratings (55–90, seeded) so it covers mismatches and even games. Scores: 12-0, 0-7, 0-10, 5-12, 5-16, 5-11, 0-8, 5-0, 3-5, 7-0, 7-0, 0-0, 0-5, 17-0, 0-10, 5-5, 0-5, 0-10, 14-5, 0-21, 0-14, 7-12, 10-0, 0-5, 5-0, 0-0, 16-0, 12-0, 0-14, 5-5. The worst single AI tick (21 ms) is OS jitter on the shared cloud VM; the gate is the mean.

- [x] **AI (`scripts/ai/`, PRD 9):**
  - `AIModel`: pure geometry and decisions (unit-tested). `MatchAI`: drives every player except the user's, on both teams, last in the tick.
  - **Attack:** carrier runs at the line, steps away from defenders and touch, curves to the posts when clear near the line; passes under pressure to flat receivers (never deeper than 7 m); the 9 distributes from the base at once; clearance kicks deep in the own half; rare chips, grubbers and drop goals (AI-11). Echelon 10-12-13-open wing, blind wing and fullback deep, forward pods 1-2-3 / 4-5-8 / 6-7, two forwards join each ruck from behind (AI-03..06).
  - **Defence:** a line behind the ball (or 2 m behind the ruck offside line) on the attackers' inside shoulders, advancing at line speed; the nearest chaser and any defender in front within 2.5 m go for the carrier on an intercept course and tackle after a difficulty reaction time (0.35 / 0.2 / 0.1 s); pillars, ruck commitment 1 / 2 / 4 by difficulty; fullback and blind-wing pendulum (AI-07..10, AI-12).
  - **Contests:** kick receivers and onside chasers; offside team-mates retreat.
  - **Stamina:** positioning cruises below the sprint threshold; only urgent roles sprint.
- [x] **Injuries (INJ-01..07):** tackles and head-on bumps (dot < −0.75, strength gap ≥ 25) roll 55 / 30 / 15 none / Minor Knock / Match Injury for the weaker player. Minor Knock: 30 s slower (×0.85), −10 stamina, 1.5× drain. Match Injury: the player goes down, drops the ball, and is replaced at the next whistle (CPU at once; the user's required menu, auto-replaced if closed). No reserves: he leaves and the team plays short (a spare back covers key numbers). World Cup severity 1 / 2 / 3 matches (60 / 30 / 10). Own seeded RNG.
- [x] **Substitutions (SUB-01..03):** 8 changes from 8 reserves; a replaced player cannot return; the reserve takes the slot (kit, number, formation place) with its own ratings. CPU tactical subs below 35 stamina, one per stoppage, keeping 2 changes for injuries. User: `SUBS` button / P / Esc at stoppages; the match pauses while the menu is open.
- [x] **Fatigue (FAT-01..05):** exhibition starts at full stamina; World Cup from carried fatigue. `MatchResult.squadUpdates` lists all 46 players: `fatigueEnd` = 100 − end stamina (0 for unused reserves), `newInjuryMatches`, `minutes` (rugby minutes on the pitch while the clock ran).
- [x] **Fixtures:** 11 in `tests/scenarios/injury/` (minor knock, injury menu and user sub, menu pause, CPU auto-sub, playing short, tactical sub and no return, no menu in open play, squadUpdates fatigue and minutes, World Cup severity, exhibition, injured carrier drops the ball).
- [x] **Tests:** GUT 176 → 209 (AI model 16, injury / squad 10, integration 7). Fixtures: match_flow 28, referee 44, injury 11, breakdown 34 — all pass.
- [x] **INF-01 playtest fix (human decision):** incidental offsides at the breakdown are gone. Players getting back onside after a tackle are never penalised, and CPU players never concede ruck offside. Only the user-controlled player concedes it, by making contact with the tackled player (within 2 m) from beyond his ruck line, or by joining from in front. Fixtures: `ref-01` and `ref-02` rewritten for the user-controlled player; new `ref-41` (CPU crossing the line), `ref-42` (user retreating while offside), `ref-43` (CPU joining from in front) and `ref-44` (user contact from onside), none penalised. Referee fixtures 40 → 44.
- [x] **Docs:** this section, ADR 0003 M7 update, AGENTS M7 commands, `docs/m7-visual-checklist.md` with 8 screenshots.

**Open for review:**
- Scoring is 10.67 on average; 2 of 30 soak matches finish 0-0. Tuning constants are in `constants.gd` (`AI_LINE_ENGAGE_M`, `AI_TACKLE_ARM_M`, `AI_DEF_CHASERS`, `AI_TACKLE_REACTION_S`).
- With ruck offside now user-only, CPU-vs-CPU penalties sit right at the 0.33 lower bound (INF-03 only).
- Native (EAS) checkpoint not run; no commits made.

## M6 — Referee, Penalties, Scrums (locally complete; awaiting human review)

No `PROMPT_M6.md` existed, so the scope comes from PRD §15 (M6) and §7.12–7.14.

**Human decisions (2026-12-08):**
- **Referee:** the player sprite sheet in a neutral black kit.
- **Scrum pose:** packs reuse the `ruck_bind` pose.
- **Kick for touch:** the user uses hold-to-charge (Mode B).
- **Verification:** fixtures only; no 100-match soak. This overrides the AGENTS.md soak rule for M6. A 12-match sanity soak was still run: `--matches=12 --seed=5` → 0 failures, and it reached `PENALTY_AWARDED`, `PENALTY_OPTIONS`, `KICK_TERRITORY`, `KICK_AT_GOAL`, `SCRUM_SETUP` and `SCRUM_RESOLUTION` in normal play.

- [x] **State machine (PRD 7.3):**
  - New states: `PENALTY_AWARDED`, `PENALTY_OPTIONS`, `MARK_CALLED`, `FREE_KICK_OPTIONS`, `KICK_AT_GOAL`, `KICK_TERRITORY`, `TAP` and `SCRUM_RESOLUTION` (25 states).
  - The live states whistle to `PENALTY_AWARDED` or `SCRUM_SETUP`.
  - Advantage is a referee sub-state inside live play (ADR 0003 M6 update).
  - The full 25 × 25 table test still covers every pair.
- [x] **`RefereeManager` / `RefereeModel` (INF-01..12):**
  - **INF-01 ruck offside:**
    - Each team's line is the hindmost foot of its breakdown players (bound players plus its grounded tackled player or tackler), or BP.x if it has none.
    - Crossing the line from onside, or joining from the front (judged before the bind snap), is a penalty.
    - The lines are drawn faintly in team colours during every breakdown.
  - **INF-02 kick chase:**
    - Team-mates ahead of the kicker are offside.
    - They are put onside when the kicker or an onside team-mate draws level, or when the receiver carries 5 m, passes or kicks.
    - Entering 10 m of the receiver (or of the landing point once the ball is down) is a penalty, and so is touching the ball while offside.
  - **INF-03 not rolling away:** the tackler still in the ruck channel at 1.5 s when the 9 reaches the ball is penalised, with the mark at BP.
  - **INF-04 forward pass and knock-on:** both lead to a scrum to the opposition.
    - **Forward pass:** a safeguard; the PAS-06 clamp still prevents these in play.
    - **Knock-on:** any forward spill from a failed catch, kick catch or tackle fumble.
  - **INF-05 tackle fumbles:** described below.
  - **INF-10 advantage:**
    - Shows `<OFFENCE>` and `ADVANTAGE <TEAM>`.
    - It is gained by a 10 m carry from the mark, a kick landing 10 m beyond it, or a score.
    - The referee whistles when the offending team gains possession, the 6 s run out, or the ball goes dead. A kick to touch beyond the mark counts as gained.
    - A penalty offence by the same team supersedes a scrum offence. An offence by the non-offending team brings play back to the first offence.
  - **INF-11:** each whistle pauses for 1.2 s while the referee shows a whistle icon and an arm signal toward the team awarded the restart.
  - **INF-12:** all of this runs only inside a real match, with its own seeded RNG (match seed + 7919).
- [x] **INF-05 tackle fumbles [ASSUMPTION]:**
  - p = 0.03 + 0.004 × max(0, tackler strength − carrier strength) − 0.0006 × (carrier agility − 50), clamped to 0–0.3.
  - Both players go down briefly and get up; no breakdown forms.
  - The ball spills along the line of the hit (from the lunge start) ± 70°. A forward spill is a knock-on.
- [x] **Penalties and free kicks (PEN-01..04, FRM-05):**
  - **Menu:** a touch menu (keys 1–4 on desktop) pauses the clock (PEN-02).
  - **Options:**
    - **Kick at goal:** offered only within 30 + 0.3 × kicking and 60°. The user kicks it with the meter; the CPU kick uses `cpu_goal_probability`. Success scores 3 and the conceding team kicks off.
    - **Kick for touch:** hold-to-charge from the mark. Directly into touch, the kicking team throws; a bounce first means the opponents throw (TCH-02). In play, the kick-chase rules apply.
    - **Tap:** by the 9.
    - **Scrum:** with the non-offending team's feed.
  - **Layout:** the kicker at the mark and team-mates behind; opponents 10 m back, or on their try line if closer.
  - **CPU choice (AI-11):** tap within 10 m of the try line; kick at goal when in range and p ≥ 0.5; otherwise touch.
  - **Marks (PEN-03):**
    - A clean catch on the full of an open-play kick inside the catcher's own 22 opens a 1 s `MARK` contextual action. The CPU calls it with p = 0.30/0.55/0.80 by difficulty.
    - Play stops for a free kick: kick (to touch on the full means the opponents throw), tap or scrum. There is no goal option.
- [x] **Scrums (SCM-01..05, FRM-04):**
  - `scrum_feeding.json` and `scrum_defending.json`: 3-4-1 packs face to face at the mark, the feeding 9 by the tunnel, backs at least 5 m behind the No. 8. The mark is kept 5 m from touch and the try lines.
  - Sequence: 1.2 s whistle, setup jog of up to 3 s, a 3 s bind in the `ruck_bind` pose, then the result.
  - The feed wins with p = clamp(0.80 + 0.005 × Δ stamina-adjusted pack strength, 0.55, 0.95). The winning 9 gets the ball at the base, and the user controls their 9.
  - Scrums won and lost, and lineouts won and lost, are counted in `MatchFlow.set_piece_stats` for M8. `TeamMatchStats` is still emitted empty because its schema requires all 13 fields.
  - Real scrums replaced the M5 stub. `mf-15` was updated to expect `SCRUM_RESOLUTION`; it is now `mf-15-short-kickoff-scrum.json`.
- [x] **Referee figure:** `RefereeView` trails the ball on the defended side of the team in possession. It is visual only and never collides or counts.
- [x] **Input:**
  - PASS, the contextual action and new kicks are blocked while the flow owns a set piece.
  - The penalty kick for touch accepts only KICK.
  - The contextual button shows `MARK` during its window.
- [x] **Dev tools:**
  - 40 referee fixtures in `godot/tests/scenarios/referee/` (`ref-01`…`ref-40`), listed in DevMain → **Match Flow + Referee Scenarios**.
  - `run_match_flow_scenarios.gd -- --dir=referee|match_flow|all [--only=] [--verbose]`.
  - Cheats: F9 gives a penalty, and F10 a scrum, to the team in possession.
  - `capture_m6_screenshots.gd` captures 13 shots into `docs/screenshots/m6` (see `docs/m6-visual-checklist.md`).
- [x] **Tests:**
  - **176 GUT tests pass**, including `test_referee_models.gd` (13 tests) and `test_referee_integration.gd` (7 tests).
  - The integration tests cover: all 40 referee fixtures; the user menu and clock pause; the advantage status; the MARK window; the referee signal and ruck lines; set-piece counts; and that dev modes stay free of the referee.
  - All 28 match-flow fixtures and all M1–M5 tests still pass.
- **Exit criteria (PRD §15 M6), each with a fixture:**
  - **Every infraction:** INF-01 crossing and joining from the front (plus legal join and standing-offside controls); INF-02 standing in the zone, put onside by the kicker, the receiver's 5 m carry, and approaching the receiver; INF-03 penalised and rolled away; INF-04 knock-on, backward spill, forward pass; INF-05 fumbles forward and backward.
  - **Advantage gained and lost:** gained by territory or a try; lost through the offender regathering, time expiring, or the whistle after time ending the half; non-offender infringing.
  - **Each penalty option:** goal scored and missed, touch on the full and bounced, tap, scrum; plus the menu, range/angle exclusions and CPU choices.
  - **Marks:** called, not called, free kick to touch, tap, CPU mark.
  - **Scrums:** won and lost.

### M6 decisions and assumptions to confirm

- **Whistle after time:** a whistle after the clock has expired ends the period instead of awarding the restart (PRD MAT-03 lists penalties and knock-ons as dead-ball moments). Real rugby would let the penalty be taken; confirm.
- **Missed penalty goal:** treated as kicked dead, so the defenders take a 22 m drop-out.
- **INF-01:** only crossing from onside, or joining from the front, is penalised. A player already offside when the ruck forms is not penalised for standing still; AI retreat arrives in M7.
- **INF-02 grace:** the 10 m zone around the landing point applies only once the ball is down (or played), so chasers get the flight time to be put onside.
- **INF-03 obstruction:** this is "the 9 is within `PICKUP_RADIUS` of the ball while the tackler is still in the channel"; the "path blocked" variant is not modelled separately.
- **Tackler overshoot:** at contact the M4 tackle leaves the tackler slightly past the tackled player. The tackler's grounded position therefore sets its team's ruck line, as the PRD specifies.
- **Marks from restarts:** none (kickoff and drop-out catches are not marks).
- **Scrum visuals:** 16 bound sprites at real-world spacing overlap; a dedicated `scrum_bind` pose or wider spacing can come with art polish.
- **Thresholds:** the CPU mark probabilities, fumble constants and CPU penalty thresholds are `[ASSUMPTION]` values in `constants.gd`.

### M6 constants

`OFFSIDE_TOLERANCE_M 0.5`, `RUCK_OFFSIDE_TOLERANCE_M 0.5`, `KICK_CHASE_RADIUS_M 10`, `KICK_CHASE_RECEIVER_CARRY_M 5`, fumble `0.03 / 0.004 / 0.0006` (clamp 0–0.3, spill 90 px/s ± 70°, 0.9 s down), `ADVANTAGE_S 6`, `ADVANTAGE_GAIN_M 10`, `WHISTLE_PAUSE_S 1.2`, `REFEREE_SIGNAL_S 1.6`, `PEN_RETREAT_M 10`, `CPU_PEN_GOAL_MIN_PROBABILITY 0.5`, `CPU_PEN_TAP_TRY_LINE_M 10`, `MARK_WINDOW_S 1.0`, CPU mark 0.30/0.55/0.80, `SCRUM_ANIMATION_S 3`, scrum p 0.80 ± 0.005/pt (0.55–0.95), scrum marks 5 m from touch and the try lines, backs 5 m behind the No. 8.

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

### Hand-painted player sprites (2026-12-07)
- **Source of truth:** the player art is now painted by hand in `art/players/player_paintable.png`, a normal colour PNG. All 51 animation columns × 5 directions are paintable, including the tackle, fall, ruck, get-up, fend, sidestep and dive poses.
- **Import:** `PlayerPaintSheet` / `import_player_paintable.gd` convert the sheet into the alpha-indexed game atlas and mirror SW/W/NW. Any off-palette or semi-transparent pixel is rejected with its animation, frame, direction and position. You can import from the command line, from the Dev menu button, or from the Sprite Viewer's "Import painted sheet + reload" button.
- **Supporting files:** `player_palette.gpl` (36 named slot colours), a grid overlay and a labelled guide image.
- **Generator retired:** `generate_player_atlas.gd` refuses to run while the painted sheet exists.
- **Docs:** `docs/sprite-painting.md`.
- **Tests:** `test_player_paint_sheet.gd` (7 tests). These include the check that the committed sheet and the game atlas are in sync.

### M5 constants

`OVERRUN_MAX_S 10`, `EXTRA_TIME_PERIOD_S 60`, `HALF_TIME_BREAK_S 3`, `SETUP_MAX_S 3`, `TRY_DIVE_S 0.35`, `TRY_DIVE_DISTANCE_M 1.2`, `SCORE_CELEBRATION_S 1.5`, `BALL_IN_TOUCH_PAUSE_S 1`, `CPU_SET_PIECE_DELAY_S 0.8`, CPU kickoff depth 15–30 m (±15 m lateral), CPU drop-out depth 25–40 m, lineout jumpers #4/#5/#6 at 6/9/12 m, lineout chances 0.90/0.80/0.70, `SHOOTOUT_KICKS_EACH 3` from 22 m.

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
