# AGENTS.md: Retro Rugby Cup

Working rules for AI coding agents (and humans) on this repository. Read this file first, then `PRD.md`.

## 1. Source of truth

- **`PRD.md` is the spec.** If code and PRD disagree, the PRD wins unless the human says otherwise. If the PRD is ambiguous or contradicts itself, **stop and ask**; do not guess.
- Section 18 of the PRD lists decisions and assumptions. Do not silently change them. Propose a PRD edit instead.
- Cite requirement IDs (e.g., `BRK-04`, `PAS-02`, `INF-10`) in commit messages, PR descriptions, test names, and code comments where a rule is implemented.
- Track progress in `docs/PROGRESS.md` (milestone, requirement IDs done, open questions). Update it in every PR.

## 2. What we are building

A 2D, Retro Bowl-inspired, **horizontal** rugby union arcade game (15 a side), with Exhibition mode and a 24-nation World Cup-style tournament. Pixel art, on-screen joystick, running clock, continuous play, tackles that put the tackler and tackled player on the ground until the ball is recovered.

## 3. Architecture (non-negotiable)

| Layer | Tech | Owns |
|---|---|---|
| App shell | TypeScript, React Native + Expo (dev build, **not** Expo Go) | Menus, settings, lineup/roster UI, avatar/name editor, persistence, **tournament logic** (fixtures, standings, bonus points, bracket, simulator, stat aggregation) |
| Match engine | Godot 4.x, GDScript | **All in-match rules**: physics, rendering, input, AI, referee/infractions, kicking, clock, in-match menus (penalty options, substitutions), stats collection |
| Bridge | JSON messages, typed from `schema/bridge.schema.json` | The only communication path between the two layers |

Rules:
1. **No in-match gameplay rules in TypeScript.** No tournament logic in Godot.
2. TS and Godot share **no mutable state**. Everything crosses the bridge as a command or an event.
3. A bridge change starts in `schema/bridge.schema.json`, then regenerate types for both sides (`tools/`), then implement.
4. Embedding approach and fallback are in PRD ARCH-01/02; the decision record lives in `docs/adr/`.

## 4. Orientation and coordinates (easy to get wrong)

- The pitch is **horizontal**. Try zones are at the **left and right** screen edges. Touchlines are the **top and bottom**.
- **x = along the pitch** (left → right), **y = across the pitch** (top → bottom, y grows downward).
- Never assume "up" is forward. Use `attackDir`, `ATTACK_SIGN`, and the axis helpers (`m_to_px_x`, `m_to_px_y`, `m_to_px_dir`).
- Teams **always switch ends at half-time**.
- Pitch meters: x ∈ [−10, 110] (try lines at 0 and 100, halfway 50, 22 m lines at 22 and 78, 10 m lines at 40 and 60); y ∈ [0, 70] (5 m and 15 m lines at 5/15/55/65; posts centered at y = 35). The scale is **non-uniform**: width and length scale independently (PRD FLD-04).
- Pitch width is **3x** Retro Bowl's across-field width; pitch length matches Retro Bowl's long dimension (PRD FLD-02/03).

## 5. Code and project conventions

- **TypeScript:** `strict: true`, ESLint + Prettier, no `any` without a comment, Jest for tests.
- **GDScript:** typed GDScript (static typing everywhere), `snake_case`, one class per file, GUT for tests. Use signals for events between nodes; keep systems (`TackleSystem`, `PassingSystem`, `RefereeManager`, `StatsTracker`) as separate, testable units with no scene dependencies where possible.
- **Constants:** every tunable number lives in `godot/scripts/config/constants.gd` (or `app/src/tournament/constants.ts` for tournament values). **Never hard-code a tunable inline.** PRD Section 13 lists the defaults.
- **Randomness:** gameplay randomness uses the **seeded RNG owned by `MatchController`**. Never call global `randf()`/`Math.random()` in game logic. Same seed + same inputs must produce the same match.
- **Determinism:** no frame-rate-dependent rules. Use fixed-timestep logic or delta-scaled logic that tests can drive.
- **Pixel art:** nearest-neighbor filtering, palette-swap shader for team colors and avatars (one base sheet, no per-team duplicates).
- **Data over code:** formations live in `godot/data/formations/*.json`; nations, pools, and bracket live in `app/src/data/`.
- Keep files and functions small. Prefer clear names over comments, but comment the *why* of any rule tied to a requirement ID.

## 6. Testing requirements

- Every rule in PRD Section 7 and Section 11.3 needs automated tests **before or with** the implementation.
- Rule tests use **scenario fixtures** (positions, velocities, timings, seed) and assert outcomes. Examples that must always stay green:
  - Turnover only when `N_def > N_att` for 1.5 s continuously; the timer resets if the condition breaks at 1.4 s (BRK-04).
  - Passes are never forward; tap selects the nearest eligible player, longer holds select further ones (PAS-02, PAS-07).
  - 9 recovers the ball; if the 9 was tackled, the 10 does (REC-01/02).
  - Tournament bonus points at exact boundaries: 3 vs 4 tries, 7-point vs 8-point losing margin (TRN-10).
  - Conversion spot lies on the line perpendicular to the try line through the grounding point (SCR-02).
- Run the **headless seeded soak test** (100 matches, no state lasting > 30 s without a valid transition) before closing M5 and every milestone after it.
- Do not delete or weaken a failing test to make it pass. Fix the code or ask.

## 7. Assets and legal

- **Original assets only.** Emulate Retro Bowl's *style*; never copy its sprites, audio, text, UI, or code.
- No real player names. Players are fictional with editable names and avatars.
- Nations and national colors are allowed. **No federation crests/logos, no official kit designs or sponsors, no World Rugby / Rugby World Cup trademarks.** The tournament is "Retro Rugby Cup".
- Any third-party library must be permissively licensed and recorded in `docs/THIRD_PARTY.md`.

## 8. Desktop-first development (saves slow, limited builds)

- Develop and verify gameplay **on desktop in standalone Godot** (PRD Section 4.6). Do not wait for, or run, a mobile build to test a rule.
- The match engine depends only on the **bridge interface**; use `LocalTransport` + the Mock App panel on desktop, `NativeTransport` in the app.
- Every rule gets a **scenario fixture** (`godot/tests/scenarios/*.json`) that runs visually from the dev menu **and** headlessly in GUT. Use the dev overlay (`F1`), time scale, and cheat actions to inspect behavior.
- Develop Expo screens against `MockGodotBridge`; do not require Godot to build UI.
- **Native builds are integration checkpoints only** (end of M0, M5, M9, M10, or when native deps/the Godot export/bridge transport change). Use **local builds** (`npx expo run:ios|android` or `eas build --local`). **Never start a cloud EAS build without asking the human.** Reuse the dev client; use Metro fast refresh for TS.
- Check `docs/adr/0001-godot-embedding.md` for whether updated Godot content can be loaded without a native rebuild.
- Anything that can only be verified on a device (performance, haptics, safe areas) goes on the integration checklist in `docs/PROGRESS.md`.

## 9. Workflow

1. Work **one milestone at a time** (PRD Section 15). Do not start the next until the current milestone's exit criteria pass.
2. Make **small, vertical PRs** (a working slice plus tests). One concern per PR.
3. Branch naming: `m<milestone>/<short-topic>` (e.g., `m4/breakdown-turnover`). Commits: `<REQ-IDs>: <summary>` (e.g., `BRK-04: add turnover hold timer`).
4. Each PR description includes: requirement IDs covered, tests added, how to run/verify, a short demo note (GIF or description), and open questions.
5. Update `docs/PROGRESS.md` and add an ADR in `docs/adr/` for any significant technical decision (embedding approach, physics approach, state machine structure).
6. Update the **Commands** section below when you add or change scripts.

## 10. Stop and ask the human when

- A requirement is ambiguous, contradictory, or missing a number you would have to invent.
- You cannot measure or obtain something the PRD requires (e.g., Retro Bowl reference dimensions; official World Rugby bracket slots).
- Native Godot embedding in Expo fails and the WASM/WebView fallback would change the architecture.
- A change would break the bridge contract, an ADR, or a Section 18 decision.
- A change needs a **cloud EAS build** or a native rebuild outside the checkpoints in PRD DEV-12.
- You are tempted to add a feature from PRD 7.17 or the Non-Goals (maul, cards, TMO, weather/pitch conditions, online play, etc.). **Do not add them.**

## 11. Definition of done (per PR)

- [ ] Requirement IDs referenced; behavior matches the PRD.
- [ ] Tests added/updated and passing: Jest, GUT, and (when applicable) the headless soak.
- [ ] Lint, typecheck, and format pass for TS and GDScript.
- [ ] No inline tunables; constants and schema updated.
- [ ] Seeded RNG only; determinism preserved.
- [ ] `docs/PROGRESS.md` updated; ADR added if needed.
- [ ] Demo note included; no secrets, no copied or unlicensed assets.

## 12. Commands

```bash
# App (from /app)
npm install
npm run lint
npm run typecheck
npm test            # Jest
npm run format:check
npx expo run:ios    # dev build (not Expo Go)
npx expo run:android
npx expo prebuild --platform android --clean   # after adding a native module or changing app.json plugins (android/ is generated)

# Godot web export for the app (from repo root; needs the Godot 4.7 web export templates)
mkdir -p app/assets/godot
godot --headless --path godot --export-release Web
# then, from /app: npx expo prebuild --platform android --clean && npx expo run:android
# EAS builds (Android or iOS) bundle the same export: export first. The root .easignore uploads app/assets/godot/.

# Schema / codegen (from repo root)
npm run gen:bridge
npm run check:bridge

# Godot desktop (from repo root)
godot --path godot                              # standalone dev menu
godot --path godot -- --seed=7 --half=120 --difficulty=hard --side=away
godot --headless --path godot -s scripts/tools/run_headless.gd -- --fast=8
godot --headless --path godot -s scripts/tools/run_m0_checks.gd
godot --path godot -s scripts/tools/capture_m1_screenshots.gd   # M1 visual verification

# M2 desktop verification (from repository root)
godot --path godot                              # DevMain -> Players Test
godot --path godot                              # DevMain -> Sprite Viewer
godot --headless --path godot -s addons/gut/gut_cmdln.gd -gexit
godot --path godot -s scripts/tools/capture_m2_screenshots.gd
godot --path godot -s scripts/tools/run_m2_stress.gd -- --frames=600

# M2.1 desktop verification (from repository root)
godot --headless --path godot -s scripts/tools/import_player_paintable.gd   # player art is hand-painted: docs/sprite-painting.md
godot --path godot -s scripts/tools/capture_m2_1_screenshots.gd
# In Players Test, press 1–4 to select the player-size preset.

# M3a desktop verification (from repository root)
godot --path godot                              # DevMain -> Passing Test or Scenarios
godot --headless --path godot -s addons/gut/gut_cmdln.gd -gexit
godot --path godot -s scripts/tools/capture_m3a_screenshots.gd

# M3b desktop verification (from repository root)
godot --path godot                              # DevMain -> Kick Test or Kicking Scenarios
godot --headless --editor --path godot --quit   # import and compile scripts
godot --headless --path godot -s addons/gut/gut_cmdln.gd -gexit
godot --path godot -s scripts/tools/capture_m3b_screenshots.gd

# M4 desktop verification (from repository root)
godot --path godot                              # DevMain -> Breakdown Test or Breakdown Scenarios
godot --headless --editor --path godot --quit   # import and compile scripts
godot --headless --path godot -s scripts/tools/import_player_paintable.gd   # painted sheet -> game atlas (generator retired)
godot --headless --path godot -s scripts/tools/run_breakdown_scenarios.gd # all breakdown fixtures, headless
godot --headless --path godot -s addons/gut/gut_cmdln.gd -gexit           # includes the 200-sequence soak
godot --path godot -s scripts/tools/capture_m4_screenshots.gd
# Breakdown Test keys: WASD move, J = A (PASS/SWITCH/MARK), K = B (KICK/DIVE/PICK UP), click = ruck tap, R restart, F1 overlay.

# M5 desktop verification (from repository root)
godot --path godot                              # DevMain -> Play match (full match flow) or Match Flow Scenarios
godot --headless --path godot -s scripts/tools/run_match_flow_scenarios.gd
godot --headless --path godot -s scripts/tools/run_match_flow_soak.gd -- --matches=100 --seed=1   # ~20 min
godot --path godot -s scripts/tools/capture_m5_screenshots.gd
# Play match cheats: F5 clock to last 10 s, F6 end the period, F7 carrier to the try line, F8 carrier to touch.

# M6 desktop verification (from repository root)
godot --path godot                              # DevMain -> Play match, or Match Flow + Referee Scenarios
godot --headless --path godot -s scripts/tools/run_match_flow_scenarios.gd -- --dir=referee [--only=ref-07] [--verbose]
godot --headless --path godot -s scripts/tools/run_match_flow_scenarios.gd -- --dir=all   # M5 + M6 fixtures
godot --path godot -s scripts/tools/capture_m6_screenshots.gd
# M6 cheats: F9 penalty to the team in possession at the ball, F10 scrum (knock-on) to it.
# Penalty / free-kick menu: tap a button, or keys 1-4 while it is open.

# M7 desktop verification (from repository root)
godot --path godot                              # DevMain -> Play match: CPU AI on both teams, injuries, subs
godot --headless --path godot -s scripts/tools/run_ai_soak.gd -- --matches=30 --seed=1 [--half=60] [--difficulty=normal] [--verbose]   # ~8 min
godot --headless --path godot -s scripts/tools/run_match_flow_scenarios.gd -- --dir=injury   # INJ / SUB / FAT fixtures
godot --headless --path godot -s scripts/tools/run_match_flow_scenarios.gd -- --dir=all      # M5 + M6 + M7 + M8 fixtures
xvfb-run -a godot --path godot -s scripts/tools/capture_m7_screenshots.gd
# Subs menu: SUBS button (top right) or P / Esc at a stoppage; it opens by itself after a Match Injury.

# M8 verification (from repository root)
godot --headless --path godot -s scripts/tools/run_match_flow_scenarios.gd -- --dir=stats   # STA-03 fixtures
godot --headless --path godot -s scripts/tools/export_match_result_fixture.gd             # rewrites schema/fixtures/match_full_time.json
xvfb-run -a godot --path godot -s scripts/tools/capture_m8_screenshots.gd
node tools/gen_bridge.js [--check]                                                        # after any schema change
cd app && npm test && npm run typecheck && npm run lint
# Stats panel: F3 during a match; it opens by itself at full time.
# F1 debug text + all player names, F2 Mock App panel (hidden in Play match), F3 stats.
# INP-02 (2026-12-15): two buttons. J = A, K = B (double-tap K inside 45 m = drop goal); click the pitch (or gamepad X) = INP-04 tap.

# Godot (from /godot)
godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit
# On Windows, use godot_console.exe for headless commands when output is needed.
godot --headless --path . -s scripts/tools/soak.gd -- --matches=100 --seed=1   # M5
```

## 13. Glossary (quick reference)

- **BP:** breakdown point (where the tackle happened). **N_att / N_def:** attackers/defenders bound in the breakdown zone.
- **Lineout:** throw-in after the ball goes into touch. **Mark:** fair catch inside own 22.
- **Primary kicker:** designated goal kicker (default the 10); takes kickoffs, drop-outs, conversions, penalty goals.
- **Defended side (of the ball):** the side toward the team's own try zone.
- **Ruck offside line:** vertical line at the hindmost foot of a team's breakdown players.
