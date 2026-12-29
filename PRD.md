# PRD: Retro Rugby Cup

> **Audience:** AI coding agents and human developers.
> **How to read this document:** Requirements use **MUST / SHOULD / MAY**. Every requirement has an ID (e.g., `FLD-03`). Reference IDs in commits, PRs, and tests. Values marked `[CONST]` live in `godot/scripts/config/constants.gd` (or `app/src/tournament/constants.ts` for tournament values) and are never hard-coded elsewhere. Items marked `[ASSUMPTION]` are decisions made to remove ambiguity; they are listed in Section 18.
> **Revision:** v3. Merges the original Expo/Godot PRD with the earlier Godot-only PRD. Orientation is **horizontal** (try zones at the left and right screen edges).

---

## 1. Overview

**Retro Rugby Cup** is a mobile-first, single-player, 2D arcade **rugby union** game (15 a side) inspired by **Retro Bowl**: 16-bit-style pixel art, simple on-screen touch controls, a chunky readable HUD, and quick matches. Rugby is played with authentic rules (scoring, tackles, rucks, lineouts, scrums, penalties, offside, advantage), a running clock, tactical AI positioning, player attributes, squad fatigue and injuries, and a 24-team national tournament.

### 1.1 Retro Bowl fidelity (what "inspired by" means here)
- 16-bit pixel-art sprites with distinct national kit palettes, directional animations, and ground-plane shadows for depth.
- Top-down **angled** perspective with Y-sorted entities, same chunky sprite proportions and snappy animation feel.
- Retro Bowl-style **oscillating power/accuracy meter** for placed kicks and a charge-and-release kick for open play (Section 7.9).
- On-screen joystick plus large action buttons, minimal HUD, simple menu flow.
- Style is **emulated, not copied**: all art, audio, text, and code are original.

### 1.2 What is different from Retro Bowl
| Area | Retro Bowl | Retro Rugby Cup |
|---|---|---|
| Sport | American football | Rugby union |
| Pitch orientation | Vertical | **Horizontal**, try zones on the left and right edges |
| Players | Helmeted, pads | **Shirt + shorts (+ socks/boots), NO helmet** |
| Pitch width | Long and skinny field | **Touchline-to-touchline width is 3x** Retro Bowl's across-field width; try-line-to-try-line length matches Retro Bowl's long dimension (Section 5) |
| Markings | Yard lines, hash marks | **Rugby union markings** |
| Structure | Discrete downs, play selection | **Continuous play, no play selection** |
| Tackles | Play ends | Tackler and tackled player stay on the ground until the ball is recovered |
| Passing | Forward passes | **Lateral/backward only**; joystick sets direction, hold time sets distance |
| Modes | Season | **Exhibition** and a **24-team World Cup-style tournament** |
| Players/teams | Generated | Real nations in national colors, **fictional editable avatars and names** |

### 1.3 Tech stack (fixed)
- **App shell / UI / meta-game:** TypeScript, **React Native with Expo** (development build / prebuild; Expo Go is NOT supported because of native Godot embedding).
- **Gameplay engine:** **Godot 4.x** (GDScript), 2D with Y-sorting.
- **Targets:** iOS and Android (primary), web export (secondary, for desktop testing). The match screen is **locked to landscape**; menus MAY support portrait.

---

## 2. Goals and Non-Goals

### 2.1 Goals
1. A playable two-half rugby match a first-time player understands within 60 seconds.
2. Visual and control feel in line with Retro Bowl, with original assets.
3. Deterministic, testable rules (state machine in Section 7) that agents can implement and unit-test.
4. Clean separation: Expo/TS owns app chrome, persistence, and the tournament; Godot owns all in-match simulation, rendering, input, AI, and referee logic.

### 2.2 Non-Goals (v1)
- Online multiplayer.
- Real-world **players**, federation crests/logos, official kits/sponsors, or World Rugby / Rugby World Cup trademarks. Real **nation names and national colors** ARE used; the tournament has an original name ("Retro Rugby Cup"). Do not call it "Rugby World Cup" in the UI or store listing.
- Weather and pitch conditions.
- Maul, yellow/red cards and sin bins, dangerous/high-tackle penalties, scrum collapses, lineout lifting contests, TMO, 50:22 (see Section 7.17).
- Copying any retrobowl.org / New Star Games assets, code, names, or logos.

---

## 3. Reference and Fidelity

Agents MUST begin with a short `docs/reference/retrobowl-analysis.md` (REF tasks below). This does **not** block art or gameplay work except where field constants are needed.

- **REF-01** Measure from Retro Bowl screenshots: `RB_FIELD_ACROSS_PX` (Retro Bowl's across-field dimension, sideline to sideline, the field's short/skinny dimension), `RB_FIELD_LONG_PX` (the field's long dimension, end zone to end zone, including end zones), sprite height and width in px, HUD element sizes, joystick size and position. If a value cannot be measured, STOP and ask.
- **REF-02** Sample a color palette as reference. The Retro Rugby Cup palette MUST be visibly distinct (different pitch green, different UI colors).
- **REF-03** Kicking is **specified directly in this PRD (Section 7.9)**. A side-by-side check against Retro Bowl's kick feel is a tuning aid, not a requirement.

---

## 4. Architecture

### 4.1 High-level
```
┌──────────────────────────────── Expo App (TypeScript) ───────────────────────────────┐
│  Screens: Main menu, Exhibition setup, World Cup hub, Lineup, Settings, Results, Stats │
│  Tournament logic (pools, standings, bracket, simulator), persistence (expo-sqlite)    │
│                    ▲                                    │                              │
│                    │ Events (JSON)                      │ Commands (JSON)              │
│                    │                                    ▼                              │
│          ┌──────────────────── GodotBridge (TS ⇄ native ⇄ GDScript) ──────────────┐   │
│          │               Godot 4 Runtime (embedded view)                           │   │
│          │  Match simulation · Rendering · Input · AI · Referee · Stats · HUD      │   │
│          └─────────────────────────────────────────────────────────────────────────┘   │
└────────────────────────────────────────────────────────────────────────────────────────┘
```

### 4.2 Integration approach
- **ARCH-01** Godot is embedded using a native React Native embedding library (e.g., `react-native-godot`) via an Expo config plugin and a development build. Record the decision in `docs/adr/0001-godot-embedding.md`.
- **ARCH-02** Fallback (web, or if native embedding fails): export Godot to HTML5/WASM and host it in a WebView/iframe with the same message contract.
- **ARCH-03** TS and Godot communicate **only** through the bridge contract (4.5). No shared mutable state.
- **ARCH-04** All in-match rules, physics, AI, referee logic, HUD, in-match menus (penalty options, tactical/substitution menu), and rendering live in Godot. **Exception:** tournament/meta-game logic (fixtures, standings, bonus points, bracket, simulation of matches the user is not playing, stat aggregation) lives in TypeScript (`app/src/tournament/`).
- **ARCH-05** TypeScript `strict: true`; ESLint + Prettier; Jest. Godot tests with GUT.
- **ARCH-06** **Desktop-first development.** The Godot project MUST run fully **standalone on desktop** (no Expo app, no native build, no EAS build) with all gameplay, input, HUD, in-match menus, and stats working. Standalone uses `GODOT_STANDALONE_HALF_S = 60` and sample teams unless overridden. Inside the app, the app supplies the config. Section 4.6 defines the requirements that make this possible.

### 4.3 Repository structure
```
/
├─ PRD.md
├─ AGENTS.md
├─ app/                            # Expo app (TypeScript)
│  ├─ src/{screens,components,state,theme}/
│  ├─ src/bridge/GodotBridge.ts
│  ├─ src/tournament/              # pools, fixtures, standings, bracket, simulator, constants.ts
│  ├─ src/data/{nations.json,bracket.json}
│  └─ src/types/                   # generated from schema
├─ godot/
│  ├─ project.godot
│  ├─ scenes/
│  ├─ scripts/{config,match,entities,systems,ai,referee,stats,bridge}/
│  ├─ data/formations/*.json
│  ├─ assets/{sprites,tiles,audio,fonts}/
│  └─ tests/
├─ schema/bridge.schema.json       # single source of truth for bridge messages
├─ docs/{reference,adr}/
└─ tools/
```

### 4.4 Godot scene hierarchy (recommended)
```
MatchScene (Node2D)
├── PitchLayer              (TileMapLayer / Sprite2D: try zones, markings, posts)
├── YSortEntities           (Node2D, y_sort_enabled = true)
│   ├── BallShadow          (Sprite2D: linear ground tracking)
│   ├── Ball                (Sprite2D: parabolic Z offset + scale)
│   ├── HomeTeam            (Node2D → 15× RugbyPlayer CharacterBody2D)
│   ├── AwayTeam            (Node2D → 15× RugbyPlayer CharacterBody2D)
│   └── Referee             (CharacterBody2D, no collisions)
├── UserMarkerLayer         (ellipse marker + off-screen arrow)
├── KickTrajectoryOverlay   (Node2D: custom _draw() for trace line + dashed arc)
├── MatchController         (Node: clock, scoring, state machine, formations)
├── RefereeManager          (Node: offside, knock-on, rolling away, advantage, penalties)
├── StatsTracker            (Node: per-player and team stats)
└── HUD                     (CanvasLayer: scoreboard, clock, meters, touch controls, menus)
```

### 4.5 Bridge contract
TS types in `app/src/types/bridge.ts` MUST be generated from `schema/bridge.schema.json`.

**Commands (TS → Godot)**
| Command | Payload | Purpose |
|---|---|---|
| `match.start` | `MatchConfig` | Load teams/squads, settings; begin with opening kickoff |
| `match.pause` / `match.resume` | none | Pause overlay |
| `match.quit` | none | Abort |
| `settings.update` | `{ sfx, music, haptics, controlsScale, leftHanded }` | Live settings |

**Events (Godot → TS)**
| Event | Payload |
|---|---|
| `engine.ready` | `{ version }` |
| `match.score` | `{ team, type: "try"\|"conversion"\|"penalty_goal"\|"drop_goal", points, scoreboard, matchClock }` |
| `match.half_time` | `{ scoreboard }` |
| `match.injury` | `{ team, playerId, position, severity }` (informational; the substitution UI is in Godot) |
| `match.full_time` | `MatchResult` (includes stats and squad updates) |
| `match.stats` | `{ possession, territory }` (≤ 1 Hz, for HUD/debug) |
| `engine.error` | `{ code, message }` |

**Core types**
```ts
type TeamSide = "home" | "away";
type Position = 1|2|3|4|5|6|7|8|9|10|11|12|13|14|15;

interface MatchConfig {
  seed: number;
  mode: "exhibition" | "world_cup";
  matchType: "pool" | "knockout" | "friendly";  // knockout => no draws (MAT-04)
  halfLengthSeconds: number;                    // 120 | 180 | 300 (default 180)
  difficulty: "easy" | "normal" | "hard";
  userSide: TeamSide;
  home: TeamDef; away: TeamDef;
}
interface TeamDef {
  id: string; name: string; nationCode: string;   // key into nations.json
  primaryColor: string; secondaryColor: string;   // hex, national colors
  starters: PlayerDef[];                          // exactly 15, index = position-1
  bench: PlayerDef[];                             // exactly 8 reserves
  primaryKickerId: string;                        // goal kicker (default: the 10)
}
interface PlayerDef {
  id: string; name: string;
  speed: number; agility: number; strength: number; tackling: number;
  passing: number; kicking: number; stamina: number;      // 1..100
  fatigue: number;                                        // 0..100 carried in (0 in exhibition)
  injuredMatchesRemaining: number;                        // 0 = available
  skinTone: 0|1|2|3|4|5; hairStyle: number; hairColor: number; facialHair: number;
}
interface MatchResult {
  home: TeamResult; away: TeamResult;
  winner: TeamSide | "draw";
  decidedBy: "regulation" | "extra_time" | "kick_shootout";
  playerStats: Record<string, PlayerMatchStats>;
  teamStats: Record<TeamSide, TeamMatchStats>;
  squadUpdates: Record<string, { fatigueEnd: number; newInjuryMatches: number; minutes: number }>;
}
interface TeamResult { points: number; tries: number; conversions: number; penaltyGoals: number; dropGoals: number; }
```
`PlayerMatchStats` and `TeamMatchStats` are defined in Section 12.

### 4.6 Desktop-first development and testing

**Why:** native/EAS builds are slow and limited. Nearly all gameplay work MUST be developed and verified **without** building the mobile app. The app integration is a thin layer verified at a few checkpoints.

- **DEV-01** **Standalone entry scene.** `godot --path godot` (or pressing Play in the editor) opens `scenes/dev/DevMain.tscn`, which shows a small dev menu: `Play match`, `Scenarios`, and `Sim headless`. `Play match` loads `MatchScene` with `godot/data/dev/sample_match_config.json` (two sample teams, 15 starters + 8 reserves each, fictional names, avatars, a fixed seed, half length 60 s). Config fields (seed, half length, difficulty, user side, match type, team colors, injuries/fatigue) are editable in the dev menu or by command-line flags (e.g., `-- --seed=7 --half=120 --difficulty=hard --side=away`).
- **DEV-02** **Bridge transport abstraction.** `BridgeAPI.gd` is an interface with interchangeable transports: `NativeTransport` (embedded in the app) and `LocalTransport` (desktop: in-process dev panel). `MatchController` and all systems depend only on the interface, never on a transport. A **Mock App panel** in the dev menu simulates the Expo app: it sends `match.start/pause/resume/quit` and `settings.update`, logs every event, and shows the final `MatchResult` JSON.
- **DEV-03** **Desktop input.** Keyboard and gamepad per INP-04, and **mouse-emulated touch** (`emulate_touch_from_mouse`) so the on-screen joystick and buttons work on desktop. Touch layout, button sizes, and safe areas are tested on desktop by resizing the window to phone aspect ratios (a dev menu option for 19.5:9 and 16:9).
- **DEV-04** **Developer overlay** (toggle with `F1`; individual layers on `F2…F8`): current state-machine state and sub-state, clock, `N_att`/`N_def` and turnover timer, ruck offside lines, formation anchors, hitboxes and radii (tackle, pickup, catch, breakdown), pass-target candidates and cone, advantage timer, seed. **Controls:** time scale (0.1×–8×), pause/single-step, reset match, and **cheat actions** (teleport ball/players, force possession, force injury, force penalty/knock-on/mark, jump clock to last 10 s, skip to half-time).
- **DEV-05** **Scenario runner.** JSON fixtures in `godot/tests/scenarios/*.json` set the clock, score, possession, ball state, player positions/velocities, and a seed, and (optionally) a scripted input sequence and an expected outcome. The `Scenarios` menu lists and launches them visually; **GUT tests load the same files** and assert the expected outcome headlessly. Every rule in Section 7 gets at least one scenario.
- **DEV-06** **Headless simulation.** `godot --headless` runs GUT and the soak test with no rendering. A `--fast=N` flag runs the simulation at N× speed deterministically. AI-vs-AI headless matches produce `MatchResult` JSON and summary stats (soak, balance tuning).
- **DEV-07** **Standalone output.** At full time, standalone writes the `MatchResult` JSON to `user://last_result.json` and prints a readable summary.
- **DEV-08** **Input replay.** The dev build records the input stream and seed to `user://replays/*.json` and can replay it deterministically (NFR-03) for bug reproduction. Replays are loadable from the dev menu and from GUT.
- **DEV-09** **Shared contract fixtures.** `schema/fixtures/*.json` holds sample bridge messages. **Jest (TS) and GUT (Godot) both validate the same fixtures** against the schema, so the contract is verified without running the integrated app.
- **DEV-10** **TypeScript mock bridge.** `GodotBridge.ts` has two implementations: `NativeGodotBridge` and `MockGodotBridge` (plays canned events and results from `schema/fixtures/`). Expo screens (menus, lineup, tournament, results) MUST be developable and testable in the simulator/web with the mock, without Godot.
- **DEV-11** **Content parity.** Everything the app would supply (nations, rosters, colors, avatars, fatigue/injury state) has a Godot-side sample so standalone runs never need the app.
- **DEV-12** **Native build discipline.** Native app builds are **integration checkpoints only**: end of M0, end of M5, end of M9, M10, and any change to native dependencies, the Godot export/embedding setup, or the bridge transport. Between checkpoints, work happens on desktop (standalone, headless, Jest, mock bridge). Use **local builds** (`npx expo run:ios`, `npx expo run:android`, or `eas build --local`) instead of cloud EAS builds, build the dev client once and reuse it, and rely on Metro fast refresh for TypeScript changes. The agent MUST NOT start a cloud EAS build without asking the human first.
- **DEV-13** **Godot content updates.** The embedding ADR (`docs/adr/0001-godot-embedding.md`) MUST document whether updated Godot content (e.g., a re-exported `.pck`) can be loaded into an already-built dev client without a native rebuild. If it can, the workflow uses it; if not, it states the exact rebuild steps and why checkpoints are limited.
- **DEV-14** **Verification rule.** Every milestone's exit criteria (Section 15), except those marked **[INTEGRATION]**, MUST be verifiable using only desktop standalone play, headless runs, and Jest/GUT.
- **DEV-15** **Platform-only concerns** (real-device performance, haptics, safe-area/notch behavior, thermal throttling, store builds) are verified at integration checkpoints and recorded in `docs/PROGRESS.md`.

---

## 5. Pitch Specification

### 5.1 Orientation, axes, and scale
- **FLD-01** The pitch is **horizontal**. The **left and right screen edges of the pitch are the try zones**. Game axes: **x = along the pitch** (left → right, pitch length); **y = across the pitch** (top → bottom, pitch width, y increases downward as in Godot). The **touchlines are the top and bottom edges**.
- **FLD-02** Pitch **width** (touchline to touchline, the vertical screen dimension) is **3x** Retro Bowl's across-field dimension, because Retro Bowl's field is too long and skinny for rugby: `FIELD_WIDTH_PX [CONST] = 3 × RB_FIELD_ACROSS_PX`.
- **FLD-03** Pitch **length** (dead-ball line to dead-ball line, including both in-goal areas, the horizontal screen dimension) **matches Retro Bowl's long field dimension**: `FIELD_LENGTH_PX [CONST] = RB_FIELD_LONG_PX`, measured the same way as in REF-01. The resulting aspect ratio is not required to equal the real 120 m × 70 m; the stylized non-uniform scale in FLD-04 absorbs the difference.
- **FLD-04** Real dimensions are mapped proportionally: a reference pitch of **70 m wide × 100 m between try lines + two 10 m in-goal areas = 120 m long**.
  - `PX_PER_METER_X = FIELD_LENGTH_PX / 120`; `PX_PER_METER_Y = FIELD_WIDTH_PX / 70`.
  - The scale is **non-uniform (stylized)**. Positions are stored in game px; "meters" are used for markings and constants. All conversions use `m_to_px_x()`, `m_to_px_y()`, and `m_to_px_dir(unit_vector, meters)`.
- **FLD-05** Pitch coordinates in meters (used throughout this PRD): x ∈ [−10, 110] (left dead-ball line at −10, **left try line at 0**, halfway at 50, **right try line at 100**, right dead-ball line at 110); y ∈ [0, 70] (top touchline y = 0, bottom touchline y = 70).
- **FLD-06** Direction of attack: `attackDir` is `(+1, 0)` (attacking right) or `(−1, 0)` (attacking left). `ATTACK_SIGN = attackDir.x`. In the first half the **user's team attacks right**. **Teams always switch ends at half-time** (the user's team attacks left in the second half; the camera, HUD arrows, and AI use `attackDir` so nothing assumes "right").
- **FLD-07** Camera perspective follows Section 10: the full pitch **width (vertical)** is always visible; the camera scrolls horizontally.

### 5.2 Markings (rugby union)
| Marking | Screen orientation | Style | Position (meters) |
|---|---|---|---|
| Touch lines | horizontal (top and bottom edges) | **Solid** | y = 0 and y = 70 |
| Try lines (goal lines) | vertical | **Solid** | x = 0 and x = 100 |
| Dead-ball lines `[ASSUMPTION]` | vertical | **Solid** | x = −10 and x = 110 |
| Halfway line | vertical | **Solid** | x = 50 |
| 22-meter lines | vertical | **Solid** | x = 22 and x = 78 |
| 10-meter lines (from halfway) | vertical | **Dashed** | x = 40 and x = 60 |
| 5-meter lines (from touch) | horizontal | **Dashed** | y = 5 and y = 65 |
| 15-meter lines (from touch) | horizontal | **Dashed** | y = 15 and y = 55 |

- **FLD-10** NO American football markings (no yard stripes, hash marks, yard numbers, or end-zone paint).
- **FLD-11** Dashed lines use `DASH_LENGTH_M = 1` and `DASH_GAP_M = 1` (px along the dashed axis, using the matching axis scale). The 10 m lines run the full width (y = 0 to 70). The 5 m and 15 m lines run from try line to try line (x = 0 to 100).
- **FLD-12** Goal posts (H-shape) stand on each try line, centered at y = 35, crossbar at 3 m, uprights 5.6 m apart (y = 32.2 and y = 37.8), drawn in the same pixel style (upper section drawn above players via render order).
- **FLD-13** Grass has alternating mowed stripes (two greens), running vertically in 10 m bands. Surroundings are a simple pixel backdrop that never hides play.
- **FLD-14** Lines render in a dedicated layer above grass and below players; off-white.

### 5.3 Zones
`IN_GOAL_LEFT` (x < 0), `IN_GOAL_RIGHT` (x > 100), `PLAY_AREA`, and `TOUCH` (y < 0 or y > 70). The ball is in touch when it, or the player carrying it, touches or crosses a touchline.

---

## 6. Players, Positions, Attributes, and Art

### 6.1 Positions (15 per side)
| # | Position | Role summary |
|---|---|---|
| 1 | Loosehead prop | Forward; scrum, ruck |
| 2 | Hooker | Forward; **lineout thrower** |
| 3 | Tighthead prop | Forward; scrum, ruck |
| 4 | Lock | Forward; lineout jumper |
| 5 | Lock | Forward; lineout jumper |
| 6 | Blindside flanker | Forward; tackler; **deep cover (backfield pendulum)** |
| 7 | Openside flanker | Forward; breakdown specialist |
| 8 | Number eight | Forward; ball carrier |
| 9 | Scrum-half | **Breakdown ball recoverer**, distributor |
| 10 | Fly-half | **Second recoverer**, playmaker, default primary kicker |
| 11 | Left wing | Back; finisher |
| 12 | Inside centre | Back |
| 13 | Outside centre | Back |
| 14 | Right wing | Back; finisher |
| 15 | Fullback | Back; deep kick receiver; **backfield pendulum** |

- **PLY-01** Each team fields exactly 15 players, one per position, at all times except when an injured player has not yet been replaced.
- **PLY-02** Squad: **15 starters + 8 reserves**. Positions 1–8 are forwards, 9–15 are backs.
- **PLY-03** "Blindside winger" in AI rules means whichever of 11/14 is on the side of the pitch **away from the ball** (the weak side).
- **PLY-04** **Players are fictional with editable avatars and names.** Default names come from a nation-flavored fictional name generator (no real names). The user can edit, for any player on any team (persisted as overrides): name (max 16 chars, simple profanity blocklist), skin tone, hair style, hair color, facial hair. Attributes are NOT editable.
- **PLY-05** Attributes are generated deterministically per nation: base from the nation `rating` (1–100, in `nations.json`), position bias, plus seeded per-player variance (±8).

### 6.2 Attributes (1–100)
| Attribute | Effects |
|---|---|
| **Speed** | Maximum sprint velocity |
| **Agility** | Acceleration, turning radius during 8-directional cuts, sidestep/evasion window against tackles |
| **Strength** | Tackle force, fend/hand-off strength, ruck clearing, collision dominance, injury resistance |
| **Tackling** | Tackle success, tackle range |
| **Passing** | Pass speed and accuracy, interception resistance |
| **Kicking** | Kick distance, kick accuracy, goal-kick success |
| **Stamina** | Pool that depletes with sprinting, tackling, rucking. Low stamina applies progressive penalties to Speed, Agility, and Strength |

- **ATT-01** Per-position bias: props/locks/flankers/8 favor Strength and Tackling; 9/10 favor Passing; 10/15 favor Kicking; wingers favor Speed; centers favor Strength, Tackling, and Agility.
- **ATT-02** Stamina model: `stamina` starts at `100 − fatigue` (Section 7.16) and depletes with sprinting, tackling, rucking, and being tackled. Effective Speed/Agility/Strength are multiplied by `STAMINA_PENALTY(stamina)` (1.0 above 60, linearly down to 0.7 at 0).

### 6.3 Visual spec
- **ART-01** 16-bit pixel-art sprites; size `[CONST]` derived from REF-01.
- **ART-02** Each player wears a **short-sleeve shirt (national primary color, secondary trim/hoops optional), shorts, socks, boots. NO helmet, NO shoulder pads.** Avatar variety: 6 skin tones, ≥ 8 hair styles, ≥ 8 hair colors, ≥ 3 facial-hair options (incl. none).
- **ART-03** The controlled player has the user marker (Section 7.6).
- **ART-04** Home and away kits MUST contrast (ratio ≥ 3:1); otherwise the away team switches to its alternate (secondary as primary).
- **ART-05** Ball: oval pixel sprite with spin frames in flight, plus a **ground shadow** node (Section 7.9).
- **ART-06** Required animations, **8-directional** (`_N, _NE, _E, _SE, _S, _SW, _W, _NW`) where movement-based:
  - `run_*` (4–6 frames per direction, cycle speed scaled by current velocity and Speed). `carry_*` MAY be an overlay layer on `run_*` showing the ball.
  - `dive_left`, `dive_right`, `dive_diag` (4 frames): used for **try-scoring grounding** and desperation dive tackles.
  - `fall_tackled`, `fall_tackler`, `grounded_ruck` (3–4 frames): tackled, tackler, and rolled-away grounded states.
  - `pass_L`, `pass_R`, `kick_punt`, `kick_place`, `kick_drop` (2–3 frames).
  - `idle`, `catch`, `get_up`, `ruck_bind`, `celebrate`, `injured_down`, `throw_in`, `scrum_bind`, `fend`, `sidestep`.
- **ART-07** PNG sprite sheets with Godot `SpriteFrames`. Team colors and avatar parts use a palette-swap shader on a single base sheet (no per-team duplicates).

---

## 7. Gameplay Rules and State Machine

All rules below are authoritative. Implement as an explicit finite state machine in `godot/scripts/match/MatchStateMachine.gd`. Every transition MUST be unit-tested.

### 7.1 Match structure and clock
- **MAT-01** Two halves. The half length (2, 3, or 5 minutes; default 3) is set in the app options and supplied via `MatchConfig.halfLengthSeconds`.
- **MAT-02** **Running clock.** The clock runs continuously from kickoff to half-time and from second-half kickoff to full time, **including through whistles and restart setups** (tries, touch, penalties, scrums, lineouts). The clock is **paused only** for: half-time and full-time, in-match decision menus (penalty/free-kick options, tactical/substitution menu, injury substitution prompt), and **kicks at goal** (conversions and penalty goals, including aiming). `[ASSUMPTION]`
- **MAT-03** When the clock reaches 0 in a half, the half ends at the **next dead-ball moment / whistle** (ball out, score, penalty, knock-on, or ruck ball recovered). Maximum overrun `OVERRUN_MAX_S = 10`.
- **MAT-04** Winner has more points. **Pool and friendly matches may end in a draw.** **Knockout matches cannot** `[ASSUMPTION]`: if level, sudden-death extra time (up to 2 × 1:00, first score wins; kickoff by the team that did not kick off the second half), then a conversion shootout (3 kicks each from the 22 m line, centered, then sudden death). `MatchResult.decidedBy` records the stage.

### 7.2 Scoring
| Method | Points | Mechanic |
|---|---|---|
| **Try** | **5** | The ball carrier crosses the try line into the in-goal area and the **dive/grounding animation** triggers; the ball is grounded at the animation's end point (touching the try line counts). Must not be in touch. |
| **Conversion** | **2** | Kicked after a try (SCR-02) using the oscillating kick meter. |
| **Penalty goal** | **3** | Option after a penalty within kicking range (Section 7.13), kicked with the oscillating meter. |
| **Drop goal** | **3** | Kicked from open play; **the ball must bounce off the turf immediately before being struck** through the posts (SCR-03). |

- **SCR-01** A try also requires the carrier to be in possession when grounding. A grounded try ends play: the scoring side takes the conversion, then the conceding side kicks off (SCR-04).
- **SCR-02** **Conversion.** The kick is taken from a spot on the line **perpendicular to the try line through the grounding point, into the field of play** (i.e., same y as the grounding point, x measured back from the try line toward halfway). Default distance from the try line `CONV_DEFAULT_D_M = 12`; the kicker may adjust it with the joystick between `CONV_MIN_D_M = 2` and `CONV_MAX_D_M = 40` before kicking. Kicker = the team's **primary kicker**. **When the user's team scores a try, the user MUST kick the conversion** using the Section 7.9 meter; there is **no skip**. When the AI team scores, the conversion is resolved automatically (animation + probability from the kicker's `kicking`, difficulty, and kick angle/distance).
- **SCR-03** **Drop goal.** A contextual `DROP` action appears for the ball carrier within `DROP_GOAL_RANGE_M = 45` of the opposing posts. The ball is dropped, bounces (`DROP_BOUNCE_S = 0.35`, during which the kicker can still be tackled and the kick is lost), and is struck using the meter. It scores if it passes between the uprights and above the crossbar (Section 7.9). An un-bounced strike never scores. **Control:** with only two buttons there is no `DROP` button; inside `DROP_GOAL_RANGE_M` a quick double-tap of B (second tap within 0.3 s; first tap held at most 0.2 s) drops for goal, while a single short tap still kicks 0.3 s later.
- **SCR-04** After a try (and its conversion attempt), a penalty goal, or a drop goal, the **conceding team kicks off** (Section 7.5).
- **SCR-05** A successful penalty goal or drop goal ends play (kickoff by the conceding team).

### 7.3 Master state machine
```
BOOT → PRE_KICKOFF_SETUP → KICKOFF_IN_FLIGHT → OPEN_PLAY

OPEN_PLAY ↔ TACKLE_RESOLUTION ↔ BREAKDOWN → OPEN_PLAY
OPEN_PLAY → BALL_IN_TOUCH → LINEOUT_SETUP → LINEOUT_IN_FLIGHT → OPEN_PLAY
OPEN_PLAY → TRY_SCORED → CONVERSION → PRE_KICKOFF_SETUP
OPEN_PLAY → DROP_GOAL_SCORED → PRE_KICKOFF_SETUP
OPEN_PLAY → MARK_CALLED → FREE_KICK_OPTIONS → (TAP | KICK | SCRUM_SETUP)
OPEN_PLAY → INFRACTION_DETECTED → ADVANTAGE (sub-state, runs inside OPEN_PLAY)
ADVANTAGE → (advantage gained → OPEN_PLAY continues) | (not gained → PENALTY_AWARDED | SCRUM_SETUP)
PENALTY_AWARDED → PENALTY_OPTIONS → (KICK_AT_GOAL | KICK_TERRITORY | TAP | SCRUM_SETUP)
SCRUM_SETUP → SCRUM_RESOLUTION → OPEN_PLAY
22_DROP_OUT_SETUP → KICKOFF_IN_FLIGHT-like kick → OPEN_PLAY
MATCH_INJURY (flag; injured player down) → at next whistle: INJURY_SUBSTITUTION_MENU → resume restart
OPEN_PLAY → HALF_TIME → PRE_KICKOFF_SETUP (2nd half) → ... → FULL_TIME → (EXTRA_TIME | SHOOTOUT if knockout level)
```

### 7.4 Continuous play and play-stopping events
- **PLY-10** There is **no play-selection UI**. Players move by AI role logic and user control.
- **PLY-11** Play continues uninterrupted (tackles, rucks, and kicks do not reset play) until one of these **whistle events** occurs:
  1. **Try scored.**
  2. **Drop goal kicked** (successful).
  3. **Mark called** (Section 7.13).
  4. **Ball in touch** → lineout (Section 7.8).
  5. **Penalty assessed**, or **knock-on / forward pass** → scrum (Section 7.12, after advantage).
  6. **Ball dead in-goal** (22 m drop-out) or a short/dead **kickoff** (Section 7.5).
  7. **Half-time / full time.**
- **PLY-12** A **match injury** does not stop play instantly: the injured player goes down and is ignored by AI/ruck counts; play stops at the **next whistle** and the user is prompted to substitute (Section 7.15).

### 7.5 Kickoffs
- **KO-01** Kickoffs occur at game start, after every score, and at the start of the second half (and extra time).
- **KO-02** The home team kicks off at game start; the team that did **not** kick off the first half kicks off the second; after a score, the **conceding team** kicks off.
- **KO-03** Taken from the center of the halfway line (x = 50, y = 35). The kick uses the **oscillating kick meter** (Section 7.9). It must travel at least `KO_MIN_DISTANCE_M = 10` (to the receiving team's 10 m line).
- **KO-04** Short kickoff (does not reach 10 m): the receiving team is awarded a **scrum at the center** `[ASSUMPTION]`. Kickoff directly into touch on the full: lineout at the halfway line for the receiving team. Kicked dead (in-goal or over the dead-ball line): **22 m drop-out** by the receiving team.
- **KO-05** The **22 m drop-out** is a kick from the center of the kicking team's own 22 m line, using the same meter, with the same formation logic (Section 7.7).
- **KO-06** Kicker = the team's **primary kicker**. The user controls the kicker when the user's team kicks.

### 7.6 Control and the user marker
- **CTL-01** The user controls exactly one player on their team at a time. On attack: the ball carrier. On defense: the defender nearest the ball carrier (auto-switch) with manual `SWITCH`.
- **CTL-02** Ball possession is single-holder or `LOOSE`. A loose ball can be picked up by a standing player within `PICKUP_RADIUS`. A knocked/fumbled ball follows Section 7.12.
- **MKR-01** The controlled player has an **elliptical marker centered on the sprite's feet**, drawn on the ground layer in the team's secondary color.
- **MKR-02** When the controlled player is **off-screen**, an **arrow indicator** appears on the **screen edge nearest the player** (left or right), at the player's y-position (following the player on the y-axis), pointing toward the player, with the player's distance in meters.

### 7.7 Formations (kickoffs, drop-outs, lineouts, scrums, penalties)
Formations are data files (`godot/data/formations/*.json`) mapping position number → offset relative to an anchor and the team's `attackDir`. Agents MUST implement a loader and a debug overlay.

- **FRM-01** **Kickoff, kicking team:** the 10 at the ball; 9 and 15 deep behind; forwards (1–8) in a staggered line spread across y; wingers and centers outside; all behind the ball (onside).
- **FRM-02** **Kickoff, receiving team:** forwards in a pressure line `10 m` back from the halfway line (toward their own try line), 9/10 in a second line, backs (11–15) deep, spread across y.
- **FRM-03** **Lineout:** two parallel lines of players **perpendicular to the touchline** (i.e., running along y, 5 m to 15 m from touch), the two teams' lines separated by ~1 m in x. Jumpers and lifters: positions 1–5, 6, 7 `[ASSUMPTION: 7 per team]`; 8 receives behind the line; the **hooker (2) throws** from the touchline; 9 behind the lineout; backs 10–15 stand back at `BACKLINE_OFFSET_M` (≥ 10 m from the line, behind the hindmost player).
- **FRM-04** **Scrum:** both packs (1–8, 3-4-1 binding) face each other along x at the mark; the feeding 9 stands beside the tunnel; **backs hold an offside line `SCRUM_BACKLINE_M = 5` behind the hindmost foot** of their own pack.
- **FRM-05** **Penalty/free kick:** the kicker or tapper at the mark; the non-kicking team retreats `PEN_RETREAT_M = 10` toward its own try line (or to its try line if closer).
- **FRM-06** Formations clamp to the pitch (no one spawns outside the touchlines or dead-ball lines).
- **FRM-07** Setup transition is animated (players jog) and capped at `SETUP_MAX_S = 3`; unfinished players snap into place.

### 7.8 Ball in touch and lineouts
- **TCH-01** The ball is in touch when it lands on/over a touchline (y ≤ 0 or y ≥ 70), or the carrier steps on/over it.
- **TCH-02** The lineout is awarded to the team that did **not** last touch the ball, except a **penalty kick for touch**, where the kicking team keeps the throw `[ASSUMPTION]`.
- **TCH-03** The lineout is at the point on the touchline where the ball exited, clamped to x between 5 and 95, at least 5 m from either try line. The lineout line is formed perpendicular to the touchline (FRM-03).
- **TCH-04** **The user's throw uses the same passing control as PAS-01:** the Pass button hold duration sets the distance into the line. Short tap = front jumper, medium hold = middle jumper, long hold = back jumper (jumpers ordered by distance from touch; use the PAS-02 step 5 distance-matching rule). The forward-pass filter does NOT apply to throws (the line is perpendicular to the touchline); the joystick is ignored.
- **TCH-05** Contest `[ASSUMPTION]`: the throwing team's win chance is 90% to the front jumper, 80% middle, 70% back, modified by the jumper-vs-opposing-jumper `strength` difference. If lost, the opposing jumper catches it. AI throws choose jumpers by weighted random.
- **TCH-06** The catching team's 9 receives the ball (auto-pass) and play continues; the user controls the 9 (user team).
- **TCH-07** Stats: lineouts won/lost are recorded for the throwing team.

### 7.9 Kicking and ball physics
**Two-node ball (height on a 2D plane).**
- **KIK-01** **Ground shadow (`BallShadow`)** is always at Z = 0 and travels in a **strictly straight line** (`Vector2.lerp`) from the kick origin (X1, Y1) to the landing point (X2, Y2).
- **KIK-02** **Ball sprite (`Ball`)** travels along a parabola above the shadow: `y_offset = -4 × H × t × (1 − t)` for `t ∈ [0,1]`, with `H = KICK_APEX_HEIGHT_M` (converted to px). The sprite scales up slightly near the apex. **The apex height is the same for all arcing kicks; only the distance changes.** `[ASSUMPTION: grubbers are ground-rolling kicks, the one exception]`
- **KIK-03** Height `Z(t) = 4 × H × t × (1 − t)` (meters). Catching and grounding checks compare the player's ground hitbox with the **ball shadow** when `Z ≤ CATCH_Z_MAX_M` (reachable hands) or `Z = 0` (ground).
- **KIK-04** After landing, the ball bounces `N` times with decay `[CONST]` and may roll into touch, in-goal, or play.
- **KIK-05** **Goal check:** a kick at goal scores if, at the moment the ball's ground position crosses the try-line plane (x = 0 or x = 100), its `y` is between the uprights **and** `Z` there is **above the crossbar (3 m)** (i.e., the landing point is beyond the try line and the flight is high enough over the line).

**Kick overlay (`KickTrajectoryOverlay`).**
- **KIK-10** When kick mode starts, a **solid/dotted ground trace line** projects from the kicker along the ground to the targeted landing point, with a **dashed parabolic arc** drawn above it previewing the flight. The arc updates in real time as power changes.

**Mode A: Oscillating meter (placed kicks: kickoff, drop-out, conversion, penalty goal, drop goal).**
- **KIK-20** A Retro Bowl-style oscillating power/accuracy meter sweeps 0–100%; **tapping locks the power**, which sets the distance along the trace line. Aim direction is set beforehand with the joystick (reticle moves, trace line follows).
- **KIK-21** Accuracy error (lateral angle) is derived from the kicker's `kicking` attribute and the meter's distance from the sweet spot; amplified by distance and difficulty.
- **KIK-22** Maximum kick distance `KICK_MAX_RANGE_M = 25 + 0.45 × kicking`. The meter's 100% equals this range.
- **KIK-23** Kickoff/drop-out additionally require `KO_MIN_DISTANCE_M` (Section 7.5).

**Mode B: Hold-to-charge (in-game forward kicks).**
- **KIK-30** Holding the `KICK` button extends the trace line and dashed arc in real time; the charge meter runs 0 → 100% **and rolls over to 0%** while held. **Releasing executes the kick** at the charged distance (`distance = charge × KICK_MAX_RANGE_M`). The joystick sets the direction while charging.
- **KIK-31** Kick types by charge: **short tap (charge < 0.25) = low Grubber** (ground-rolling, skids); **medium hold (0.25–0.60) = Chip** over the defensive line; **long hold (≥ 0.60) = Touch-finder / territorial punt**.
- **KIK-32** Kicking requires possession and a standing player; a kick can be charged down by a defender within `CHARGE_DOWN_RADIUS` during the first 0.3 s after release `[MAY]`.

**Catching, marks, and contests.**
- **KIK-40** The nearest eligible player of either team within `CATCH_RADIUS` of the shadow at landing time can catch; contested catches resolve with a `strength`/`speed`/`agility` roll. A catch on the full by a defender inside their own 22 m line enables the `MARK` action (Section 7.13).
- **KIK-41** Only a catch of a kick **in the air** can be dropped. A ball that has landed is gathered cleanly by the first player to reach it and is never a knock-on. Catch chance on the full: `clamp(0.85 + 0.0025 × skill − 0.05 × height, 0.60, 0.98)`. A dropped catch spills in any direction and is a **knock-on** only if it goes forward (Section 7.12, INF-04), so about 1–9% of catches end in a knock-on.

### 7.10 Passing
- **PAS-01** The user passes with the **Pass button** while moving the **joystick** to indicate **direction**. **The pass fires on button release. A short tap passes to the nearest eligible player in that direction; the longer the button is held, the further the selected target.** While held, a target ring updates live (PAS-03).
- **PAS-02** **Targeting algorithm** (`PassingSystem.gd`, unit-tested):
  1. `attackDir` is `(±1, 0)` (Section 5.1). Lateral = the y direction; backward = against `attackDir`.
  2. Joystick vector `J` (normalized). If magnitude < `JOY_DEADZONE`, use the default direction toward the lateral side of the nearest teammate.
  3. Candidates = teammates in the match, excluding the passer, grounded players, and injured players.
  4. **Eligibility (no forward passes):** eligible only if `dot(candidate.pos − passer.pos, attackDir) <= PASS_FORWARD_TOLERANCE_PX`.
  5. Hold duration `t`: if `t <= PASS_TAP_MAX_S` then `D = 0`; else `D = lerp(PASS_MIN_M, PASS_MAX_M, clamp((t − PASS_TAP_MAX_S) / (PASS_HOLD_FULL_S − PASS_TAP_MAX_S), 0, 1))` (meters, converted with the axis helpers). Keep eligible candidates within a cone of `PASS_CONE_DEG = 50°` of `J`; choose the one whose distance from the passer is **closest to `D`** (D = 0 gives the nearest; ties go to the nearer). If none, widen the cone to 90°, then 180°. If still none the pass is **cancelled** (visible "no pass" shake and sound; ball retained).
  6. If `J` points **forward** (along `attackDir`), only the lateral component (y) of `J` is used; if that is ~0, select the nearest eligible teammate beside or behind.
- **PAS-03** A target ring shows the currently selected target while the button is held.
- **PAS-04** Passes are fast and flat; speed and accuracy depend on `passing`. Longer passes are slower, less accurate, and easier to intercept (interception: a defender within `INTERCEPT_RADIUS` of the flight line, probabilistic).
- **PAS-05** After a pass, user control switches to the receiver. Passing requires the passer to be in state `CARRYING`.
- **PAS-06** Forward passes are impossible by design from user/AI targeting; the infraction check (INF-04) remains as a safeguard.
- **PAS-07** Tests MUST cover: tap selects nearest; medium hold selects the 2nd candidate when one exists at that distance; max hold selects the furthest in cone; none eligible cancels; forward joystick uses the lateral component.
- **PAS-08** AI passers do not use hold timing; they use the same eligibility filter and pick a distance by decision logic.

### 7.11 Tackles, breakdown, and ball recovery
**Tackle**
- **TKL-01** A tackle is attempted when a defender is within `TACKLE_RADIUS` of the carrier and performs the tackle (user: `DIVE` (B) — a carrier within 2.5 m is tackled, and a press slightly out of range is buffered 0.3 s; otherwise the player dives the way he is running for 0.4 s and gets up like a missed tackler; AI: automatic; user defenders may also auto-tackle at very short range).
- **TKL-02** Success = `f(tackler.tackling, tackler.strength, carrier.strength, carrier.agility, carrier.speed, approach angle, number of tacklers)`. Seeded RNG; `TackleSystem.gd`.
- **TKL-03** **Evading is removed** (human decision, two-button controls): carriers no longer sidestep or fend. A tackler who misses (including a whiffed dive) stumbles for `TACKLER_STUMBLE_S = 0.8`.
- **TKL-04** On a successful tackle, the **tackled player and the tackler go to the ground** (`fall_tackled`, `fall_tackler`) and **remain on the ground** (cannot move, tackle, pass, or ruck) **until the ball is recovered**. The ball is placed on the ground at the tackled player (`ON_GROUND_AT_BREAKDOWN`).
- **TKL-05** The tackle location is the **breakdown point** `BP` (x, y).
- **TKL-06** Tackles are collisions: they also feed the **injury check** (Section 7.15) and **fumble check** (Section 7.12, knock-on).

**Rolling away**
- **TKL-10** For `ROLL_AWAY_S = 1.5` after a tackle, the grounded **tackler** may **roll away** (`grounded_ruck` state): a contextual `ROLL AWAY` input moves the tackler out of the **ruck channel** (a strip `RUCK_CHANNEL_W_M = 2` wide extending from the ball toward the attacking team's own try line, along x, i.e., the scrum-half's approach lane) while remaining grounded. The tackler stays down until recovery either way. There is no `ROLL AWAY` input: the user's tackler always rolls away automatically (TKL-11).
- **TKL-11** The user's tackler always rolls away automatically (the `assistedRollAway` setting no longer has an effect). AI tacklers roll away automatically, failing with a probability set by difficulty (hard: 2%, normal: 6%, easy: 12%). See INF-03 for the penalty.

**Ball recovery**
- **REC-01** The **9 (scrum-half) of the team in possession** runs to `BP` and recovers the ball. For the **user's team**, when the 9 reaches `PICKUP_RADIUS` of the ball and `BRK_MIN_S` has elapsed, **`PICK UP`** (the B button) becomes active; pressing it makes the 9 pick up the ball **and switches user control to the 9**. For **CPU teams**, the 9 picks up the ball a random `0.5–2.0 s` after reaching the breakdown.
- **REC-02** If the tackled player is the 9, the **10 (fly-half)** recovers. If the 10 is unavailable (grounded, injured, or the tackler), the nearest standing teammate recovers.
- **REC-03** When the ball is recovered (`RECOVERED`), the tackled player and tackler **get up** (`GET_UP_S = 0.8`) and play resumes (`OPEN_PLAY`).
- **REC-04** Recovery is blocked if the turnover rule triggers.

**Breakdown participation and turnovers**
- **BRK-01** The **breakdown zone** is a circle of radius `BREAKDOWN_RADIUS_M = 3` centered on `BP`.
- **BRK-02** Any standing player may **join** the breakdown by entering the zone and pressing `RUCK` (user) or by AI decision. Joined players enter `ruck_bind` and cannot move or tackle until resolution. **Joining must be from behind the player's team offside line (INF-01); joining from the front is offside.**
- **BRK-03** `N_att` and `N_def` = the number of each team's players currently `ruck_bind`-ed in the zone (the grounded tackled player and tackler do **not** count).
- **BRK-04** **Turnover rule:** if `N_def > N_att` continuously for **`TURNOVER_HOLD_S = 1.5 s`**, the breakdown is a **turnover**: possession switches to the defending team; the nearest defending participant picks up the ball; all release. If `N_def <= N_att` at any instant, the timer **resets to 0**.
- **BRK-05** If `N_att >= N_def`, recovery proceeds per REC-01/02 after `BRK_MIN_S = 0.6`.
- **BRK-06** `N_def`, `N_att`, and the turnover timer MUST be shown in the debug HUD (dev builds) and as a subtle bar over the breakdown in release builds.
- **BRK-07** If neither team has participants and the ball is not picked up for `BRK_TIMEOUT_S = 6`, nearest players of each team auto-contest; the nearest recovers.
- **BRK-08** Stats: **ruck retention** counts attacking breakdowns where the attacking team recovers the ball (Section 12).

### 7.12 Infractions and the referee (`RefereeManager`)
The `RefereeManager` monitors rules in real time and applies **advantage** before whistling.

**Tracking: "last played" reference.** The manager stores `lastPlay = { team, x }`, updated whenever a player touches, plays, passes, kicks, or carries the ball (while carried, `x` is the carrier's x). For a team `T` with `ATTACK_SIGN = s`, a player `p` is **in an offside position** iff `s × (p.x − lastPlay.x) > OFFSIDE_TOLERANCE_M` **and** `T = lastPlay.team`. A player in an offside position **remains offside until another player touches the ball** (updating `lastPlay`) or is put onside.

- **INF-01** **Offside at the ruck.** For each team, the **ruck offside line** is a vertical line (constant x) at the **hindmost foot** of that team's players in the breakdown (participants and the grounded tackled player/tackler of that team), measured against its own attack direction. If a team has no participants, the line is at `BP.x`. A player who crosses their team's ruck offside line toward the opposition before the ball is cleared (and who is not a legitimate participant who joined from behind) is **offside**: penalty to the opposing team (INF-06). The line is drawn as a faint overlay during breakdowns.
- **INF-02** **Offside in kick chase.** After a kick, team-mates of the kicker who are **ahead of the kicker** (offside position) must not come within `KICK_CHASE_RADIUS_M = 10` of the **receiver** (the opposing player who first plays the ball; the ball's landing point if there is no receiver) before being **put onside**. A player is put onside when the **kicker**, or an **onside teammate** (one who started behind the kicker), runs past them in the attack direction, or when the receiver carries the ball ≥ 5 m, passes, or kicks. Entering the radius while offside, or **touching the ball while in an offside position**, is an infraction (penalty).
- **INF-03** **Not rolling away.** A **tackler** still in the **ruck channel** (TKL-10) `ROLL_AWAY_S = 1.5` seconds after the tackle **and** obstructing the recovering scrum-half's route to the ball (the 9 within `PICKUP_RADIUS` or path blocked within the channel) is penalized.
- **INF-04** **Forward pass / knock-on.** A pass whose vector at release has a positive forward component relative to the attacking try line (`delta_x × ATTACK_SIGN > PASS_FORWARD_TOLERANCE_PX`), **or a dropped/fumbled ball that bounces forward** (relative to the team's attack direction) before another player touches it, is a **scrum** to the opposition at the mark (after advantage). A ball that spills **backward or sideways** is play-on.
- **INF-05** **Fumbles.** On tackles with a large `strength` differential, awkward catches under pressure, and failed pass catches, the ball may spill with probability `f(strength, agility, passing/catching context, pressure)`; the spill direction is random with a bias along the impact direction.
- **INF-06** **Penalty awarded** for INF-01, INF-02, INF-03. Mark = the position of the infringement (INF-02: where the offside player is, INF-03: `BP`).
- **INF-10** **Advantage.** On an infraction, the referee plays advantage: an **"ADVANTAGE"** banner displays on screen. The non-offending team has `ADVANTAGE_S = 6` seconds (range 5–7) to gain advantage: **gain** = moves the ball ≥ `ADVANTAGE_GAIN_M = 10` toward the opposition try line from the mark, scores, kicks to touch/territory beyond the mark, or otherwise clearly improves position. If the non-offending team **loses possession** or fails to gain within the window, the referee **whistles** and awards the penalty/scrum **at the mark**. If advantage is gained, the infraction is forgotten and the banner clears.
- **INF-11** Whistle events pause live-ball logic and transition via the state machine (Section 7.3); the referee (`Referee` node) animates a whistle/arm signal and faces the restart.
- **INF-12** All infraction checks are seeded and unit-tested with scenario fixtures (positions and timings).

### 7.13 Penalties, free kicks, and marks
- **PEN-01** On a penalty, the **non-offending team** chooses (user via on-screen menu, AI via logic): 
  1. **Kick at goal** (3 points): available when within kicking range `PENALTY_GOAL_MAX_RANGE_M = 30 + 0.3 × kicker.kicking` of the posts and within `PENALTY_GOAL_MAX_ANGLE_DEG = 60` of the center. Uses the oscillating meter (KIK-20); **the user kicks their own penalty goals**.
  2. **Kick for touch/territory** `[ASSUMPTION: the earlier "Kick" option split in two]`: a kick using Mode B (or the meter); if it goes directly into touch, the **kicking team throws in** (TCH-02).
  3. **Tap**: a quick restart; the ball is placed, the 9 (or nearest player) taps and play continues; defenders must be 10 m back (FRM-05).
  4. **Scrum**: scrum at the mark with the non-offending team's feed (Section 7.14).
- **PEN-02** The penalty options menu pauses the clock (MAT-02).
- **PEN-03** **Mark (fair catch).** When a defender **cleanly catches an opponent's kick on the full inside their own 22 m line**, `MARK` (the A button) is active for `MARK_WINDOW_S = 1.0`; pressing it (user) or AI decision (probability by difficulty) calls a **mark**. Play stops; the catching team gets a **free kick** from the spot with options: **Kick** (no goal attempt), **Tap**, **Scrum**. If the button is not pressed, play continues.
- **PEN-04** Penalty/free-kick kicker = primary kicker by default; for a tap, the nearest 9.

### 7.14 Scrums
- **SCM-01** Scrums are awarded for knock-on/forward pass (INF-04), short kickoffs (KO-04), or as a chosen penalty/free-kick option. The **feed** goes to the non-offending team.
- **SCM-02** Formation: FRM-04. Scrums take 3 s (`scrum_bind`). In scrums involving the user's team, screen taps during the bind push (INP-04); CPU-vs-CPU scrums have no input.
- **SCM-03** Feed team wins the ball with probability `p = clamp(0.80 + 0.005 × (feedPackStrength − oppPackStrength), 0.55, 0.95)`, where `packStrength` is the mean `strength` of positions 1–8 (stamina-adjusted). Otherwise the opposition wins the ball against the head. When the user's team is in the scrum, `lead = clamp((userTaps − cpuTaps) / 8, −1, 1)`, where the CPU pushes at 3 / 4 / 5 taps a second (easy / normal / hard); the user's chance of winning the ball moves by `lead × 0.3`, kept within 0.2–0.98. CPU-vs-CPU scrums use `p` unchanged.
- **SCM-04** The winning team's 9 receives the ball at the scrum base (user control switches to the 9 if it is the user's team); play continues from `OPEN_PLAY`.
- **SCM-05** Stats: scrums won/lost per team.

### 7.15 Injuries and substitutions
**Injury check (collisions)**
- **INJ-01** **Trigger:** a **near-direct head-on collision** (`dot(velocity_A_dir, velocity_B_dir) < INJ_COLLISION_DOT = −0.75`) between two players with a **large Strength differential** (`abs(strength_A − strength_B) >= INJ_STRENGTH_DIFF = 25`). The **lower-strength** player rolls an injury check. Tackles are collisions (TKL-06).
- **INJ-02** **Roll** `[ASSUMPTION]`: 55% no injury, 30% **Minor Knock**, 15% **Match Injury**.
- **INJ-03** **Minor Knock:** temporary speed and stamina debuff for `MINOR_KNOCK_S = 30` seconds (scaled from "2 in-game minutes" to the compressed clock); the player stays on the pitch.
- **INJ-04** **Match Injury:** the player goes down (`injured_down`) and is removed from play (not counted in rucks, not a pass target, AI ignores). **Play continues until the next whistle**, then the **tactical/substitution menu** opens with the injured player flagged and the user must substitute a reserve (if any remain). The clock is paused during the menu (MAT-02). The AI team substitutes automatically.
- **INJ-05** If no reserve is available (all 8 used), the team plays with 14 and the AI rebalances.
- **INJ-06** **World Cup mode:** a Match Injury sets `injuredMatchesRemaining` to **1–3** (severity roll `[ASSUMPTION]`: 60% / 30% / 10%) and the player misses that many subsequent matches. Minor Knocks have no carry-over.
- **INJ-07** Resume: after substitution, the match restarts from the whistle event that opened the menu.

**Substitutions**
- **SUB-01** Up to **8 tactical/injury substitutions per match** (the 8 reserves).
- **SUB-02** The **pause/tactical menu** (Godot) is accessible during **any stoppage** (try, touch, penalty, scrum, halftime), showing stamina and injury status. A substituted player cannot return `[ASSUMPTION]`.
- **SUB-03** A substitute takes the position slot of the player replaced.

### 7.16 Fatigue and stamina carry-over
- **FAT-01** Per-match stamina (ATT-02) depletes during play.
- **FAT-02** **World Cup mode only:** at full time, each player who played has `fatigue_end = 100 − stamina_end`. Between matches, `fatigue_next = fatigue_end × (1 − REST_RECOVERY)` with `REST_RECOVERY = 0.6` per tournament round. The next match starts with `stamina = 100 − fatigue_next`. Reserves who did not play have `fatigue_end = 0` (recovering any prior fatigue).
- **FAT-03** Exhibition: all players start at full stamina with no injuries.
- **FAT-04** Godot returns `squadUpdates` (fatigue, new injuries, minutes) in `MatchResult`; TS persists them.
- **FAT-05** Simulated (non-user) teams do not track fatigue or injuries `[ASSUMPTION]`.

### 7.17 Deliberate simplifications (v1)
No maul (offside "Ruck/Maul" applies to the ruck only), no yellow/red cards, no high/dangerous-tackle or collapse penalties, no scrum engagement mini-game, no lineout lifting contest, no TMO, no 50:22, no weather/pitch conditions. Agents MUST NOT add these without a PRD update.

---

## 8. Controls and Input

- **INP-01** On-screen virtual **joystick** (left-bottom by default; mirrored for left-handed setting), Retro Bowl-like size and feel.
- **INP-02** Right-side buttons (≥ 56 dp, pixel-art):
  - **A: Contextual** - offense = `PASS` (hold = distance, PAS-01; also throws lineouts), defense = `SWITCH` (switch character control), receiving kick = `MARK` (for a catch inside own 22)
  - **B: Contextual** - offense = `KICK` (hold-to-charge, KIK-30; also taps to lock the oscillating meter), defense = `DIVE` (dive in travelled direction), ruck = `PICK UP` (scrum-half at the ball)
- **INP-03** Contextual rules: carrying = joystick moves, `PASS` (A) / `KICK` (B); defending = `SWITCH` (A) / `DIVE` (B); catch inside own 22 = `MARK` (A); the 9 at the ball = `PICK UP` (B); user lineout = A throws in; placed kicks = B locks the meter. A screen tap adds a player to a ruck or pushes in a scrum (INP-04).
- **INP-04** Screen tap/click - add a player to a ruck with each tap, builds momentum for team during scrum. Each ruck tap commits one more of the user's players; he runs in from behind his ruck line and binds on arrival. Scrum taps follow SCM-03.
- **INP-05** Keyboard fallback for web: arrows/WASD + `J` associate with "A" button, `K` associate with "B" button.
- **INP-06** Haptics: light on pass, medium on tackle, success on score, warning on injury/whistle. Toggleable.
- **INP-07** All input is processed in Godot. TS sends only `settings.update`.
- **INP-08** In-match menus (penalty options, free-kick options, tactical/substitution menu, pause) are Godot overlays, touch-first, readable at default scale.

---

## 9. AI and Tactical Positioning

Each team tries to get the ball into the opponent's try zone and prevent the opponent from doing the same. A team defending the **left** try zone scores in the **right** zone and must maintain defensive position to the **left** of the ball (the **defended side**); a team defending the **right** zone does the reverse. There are 29 AI-controlled players on the pitch at any time (the user controls one).

- **AI-01** **Defended-side rule.** Each AI player tries to stay on the defended side of the ball. If a player is on the scoring side of the ball (e.g., during a kick) while another player has possession, that player must **return onside** by reaching the defended side (x-axis) of the ball. An offside player remains offside until another player touches the ball (Section 7.12); an offside player who touches the ball concedes a penalty.
- **AI-02** **Per-player FSM:** `SUPPORT_ATTACK`, `SHAPE_DEFENSIVE_LINE`, `CHASE_BALL`, `JOIN_BREAKDOWN`, `RECOVER_BALL`, `RECEIVE_KICK`, `RETURN_ONSIDE`, `RETURN_TO_FORMATION`, `SET_PIECE`.
- **AI-03** **Scrum-half (9):** tracks to the base of every breakdown/ruck **on the defended side of the ball** to recover the ball. User team: picks up when the user presses `PICK UP`. CPU team: picks up 0.5–2.0 s after reaching the breakdown. If the 9 was tackled, the **10** recovers.
- **AI-04** **Backline echelon (10, 12, 13, 11, 14, 15):** maintain a **staggered diagonal echelon behind the ball** (on the defended side, in x) so every receiver is legally onside for a lateral/backward pass.
- **AI-05** **Wingers (11, 14)** clamp their y-coordinates **2 m inside the touchlines** (y ∈ [2, 68]) so they never run out of bounds while drifting.
- **AI-06** **Forward pods (1–8):** organize into 2–3 player **support pods** trailing the ball carrier. On a tackle, the nearest 2–3 forwards sprint to the breakdown to bind and secure ruck possession.
- **AI-07** **Defensive alignment and drift:** defenders retreat behind the ruck offside line, then advance together (**line speed**). Each defender locks onto an assigned attacker's **inside shoulder** (between the attacker and the center of the pitch, i.e., toward y = 35) and **slides laterally in unison** when the ball is passed wide.
- **AI-08** **Pillar and post:** two defenders immediately guard the fringes (±y) of every ruck.
- **AI-09** **Backfield pendulum:** the defensive **fullback (15)** and the **blindside winger** (the winger on the side away from the ball, PLY-03) drop deep on the defended side to cover kicks and line breaks.
- **AI-10** **Breakdown commitment by difficulty:** easy ≤ 1 extra defender; normal ≤ 2; hard ≤ 4 and times arrival to maximize `N_def > N_att` for 1.5 s.
- **AI-11** **With the ball:** run, pass (same eligibility as PAS-02), kick (punt when deep in own half or under pressure), drop goal when within range with low probability, penalty choices: goal if in range and sensible, touch otherwise, tap when close to the opposition try line.
- **AI-12** Difficulty scales reaction time, tackle bonus, pass accuracy, rolling-away failure rate, mark calling, and breakdown commitment (all `[CONST]`). No rubber-banding.
- **AI-13** Performance: AI update ≤ 2 ms/frame for 29 players on a mid-tier phone.

---

## 10. Camera, Rendering, and Audio

- **CAM-01** `Camera2D` with smooth scrolling that **tracks the ball** with a slight **look-ahead bias in the direction of play** so passing lanes, touchlines, and defensive lines stay visible. `CAM_LERP` `[CONST]`.
- **CAM-02** The pitch width (y) is always fully visible; scrolling is horizontal only. During kicks the camera pulls out slightly to show the landing area.
- **CAM-03** Render order: backdrop → grass → markings → ruck offside overlay → goal post base → shadows → players/ball (Y-sorted) → goal post upper → user marker/arrow → kick overlay → HUD.
- **REN-01** 60 FPS target (min 30) on a mid-range 2021 phone with 30 players, ball, and effects.
- **REN-02** Nearest-neighbor filtering everywhere; integer-scaled pixel art where possible.
- **AUD-01** Original chiptune SFX: tackle thud, pass whoosh, kick thump, whistle (infractions, half-time, full time, mark), crowd loop, score fanfare. Menu and match music loops, toggleable. No copyrighted audio.

---

## 11. Modes, UI, and Tournament

### 11.1 Game modes
**Exhibition (single match, no weather/pitch options)**
- **EXH-01** The user selects the **Home and Away international teams** (any of the 24 nations), which side they control, **half length (2, 3, or 5 min)**, and difficulty.
- **EXH-02** Full pre-match lineup configuration (11.2) and in-game substitutions (SUB-01..03).
- **EXH-03** Fresh squads: no fatigue or injuries carry in or out (FAT-03).

**World Cup** — Section 11.3. Persistent fatigue, stamina recovery, and injuries carry across matches (7.16, INJ-06).

### 11.2 Lineups and squad management
- **SQD-01** **Pre-Match Lineup screen:** swap starters with reserves across all 15 positions (1–8 forwards, 9–15 backs), designate the **primary goal kicker** (default: the 10; also takes kickoffs, drop-outs, conversions, and penalty goals), and inspect each player's **stamina/fatigue and injury status**.
- **SQD-02** Injured players (`injuredMatchesRemaining > 0`) cannot be selected; invalid lineups auto-fill with a warning.
- **SQD-03** Rotation matters: fatigue carried into a match reduces starting stamina (FAT-02).
- **SQD-04** Lineup state persists per tournament save.

### 11.3 Tournament (World Cup structure)
Modeled on the 2027 men's World Cup format. The tournament has an original name; nations are real, players are fictional.

**Pools (as drawn; the agent MUST re-verify against World Rugby at build time and store in `nations.json`):**
| Pool | Teams |
|---|---|
| A | New Zealand, Australia, Chile, Hong Kong China |
| B | South Africa, Italy, Georgia, Romania |
| C | Argentina, Fiji, Spain, Canada |
| D | Ireland, Scotland, Uruguay, Portugal |
| E | France, Japan, USA, Samoa |
| F | England, Wales, Tonga, Zimbabwe |

- **TRN-01** The user picks a nation and plays **every match that nation plays**. All other matches are simulated by `TournamentSimulator.ts` (seeded, rating-based; produces points and **try counts** so bonus points work).
- **TRN-02** **Pool stage:** single round robin, 3 matches per team, 6 per pool, 36 total, over 3 rounds. Default order `[ASSUMPTION]` for teams T1–T4: R1: T1 v T2, T3 v T4; R2: T1 v T3, T2 v T4; R3: T1 v T4, T2 v T3 (the official schedule MAY replace this).
- **TRN-03** **Competition points (per match):**
  | Result | Points |
  |---|---|
  | Win | **4** |
  | Draw | **2** |
  | Loss | **0** |
  | Scoring **4 or more tries** (either team) `[ASSUMPTION: 4+]` | **+1** |
  | **Losing by 7 points or fewer** (losing team only; not for a draw) | **+1** |
  Maximum 5 points per match. Values are `[CONST]`s in `app/src/tournament/constants.ts`.
- **TRN-04** Pool tie-breakers `[ASSUMPTION]` in order: competition points; head-to-head (if two teams level); points difference; try difference; points scored; tries scored; nation `rating`.
- **TRN-05** **Round of 16:** the top two in each pool (12) plus the **four best third-placed teams** (competition points, then points difference, try difference, points scored, tries scored).
- **TRN-06** Round of 16 pairings: winners of Pools A–D each play one of the four best third-placed teams; winner of E plays runner-up of D; winner of F plays runner-up of B; runners-up of A and C play the runners-up of E and F. Exact slot allocation and E/F pairing MUST come from the official bracket stored in `bracket.json` (Section 18, Q13). Then quarter-finals, semi-finals, **bronze final**, and **final**.
- **TRN-07** Knockout matches use `matchType: "knockout"` (MAT-04).
- **TRN-08** `match.full_time` provides `MatchResult`; TS computes bonus points, standings, and aggregates stats.
- **TRN-09** If the user's team is eliminated: `Sim rest of tournament`, `Watch remaining matches` `[MAY]`, or `New tournament`.
- **TRN-10** Jest tests MUST cover: points for every win/draw/loss × try bonus × losing bonus combination (including the 7-point and 8-point margins and the 3 vs 4 try boundary); pool tie-breakers; third-place ranking; Round of 16 generation for several seeded outcomes; fatigue/injury carry-over; resume from save.
- **TRN-11** National colors `[ASSUMPTION: derive hex from national/flag colors, not from copied kit designs]`:
  | Nation | Primary / Secondary | Nation | Primary / Secondary |
  |---|---|---|---|
  | New Zealand | black / white | Ireland | green / white |
  | Australia | gold / green | Scotland | navy / white |
  | Chile | red / white | Uruguay | sky blue / white |
  | Hong Kong China | red / white | Portugal | red / green |
  | South Africa | green / gold | France | blue / white |
  | Italy | azure / white | Japan | red / white |
  | Georgia | red / white | USA | navy / red |
  | Romania | yellow / blue | Samoa | blue / white |
  | Argentina | sky blue / white | England | white / red |
  | Fiji | white / blue | Wales | red / white |
  | Spain | red / yellow | Tonga | red / white |
  | Canada | red / white | Zimbabwe | green / yellow |

### 11.4 Screens (Expo)
1. **Main menu** — `Exhibition`, `World Cup`, `Stats`, `Settings`.
2. **Exhibition setup** — nations, side, half length (2/3/5 min), difficulty.
3. **Nation select** (World Cup) — 24 nations with color swatch, rating, pool.
4. **Lineup / Roster** — Section 11.2, with **avatar and name editor** (PLY-04).
5. **Tournament hub** — next fixture, standing summary, `Play Match`, `Sim to next match` `[MAY]`.
6. **Pool tables** — all pools (P, W, D, L, PF, PA, PD, Tries, Bonus, Pts).
7. **Knockout bracket** — R16 → QF → SF → bronze final → final.
8. **Pre-match** — confirm lineup, kicker, half length.
9. **Match** — full-screen Godot view (landscape).
10. **Post-match** — score, scorers, key stats (Section 12), `Rematch`/`Continue`.
11. **Stats** — per-match history and **cumulative tournament stats** (leaders: tries, tackles, meters).
12. **Settings** — SFX, music, haptics, control size, left-handed, `assistedRollAway`.

### 11.5 In-match HUD (Godot)
- Top: team names/colors, scores, running clock, half indicator, advantage banner area.
- Left-bottom: joystick. Right-bottom: buttons A and B (INP-02).
- Controlled-player marker and off-screen arrow (MKR-01/02), breakdown timer bar, ruck offside overlay, "no pass" shake, score banners (`TRY!`, `CONVERSION!`, `PENALTY GOAL!`, `DROP GOAL!`), kick meter and trajectory overlay, penalty/free-kick menu, tactical/substitution menu.

### 11.6 Persistence (TS)
- Store: settings, selected nation, avatar/name overrides, **tournament save** (seed, fixtures, results, standings, bracket, squad fatigue/injuries, lineups), match history (last 20), cumulative stats. Local only (`expo-sqlite`). No accounts or network.

---

## 12. Statistics (`StatsTracker`)

Godot's `StatsTracker` records stats per match; TS persists them per match and **aggregates across World Cup tournaments**.

**Player stats (`PlayerMatchStats`):** Tries, Try Assists, Conversions (made/attempted), Penalty Goals (made/attempted), Drop Goals, Meters Gained, Carries, Passes Completed, Tackles Made, Missed Tackles, Line Breaks, Turnovers Won, Penalties Conceded, Minutes Played.

**Team stats (`TeamMatchStats`):** Final Score, Possession %, Territory %, Total Meters Gained, Tries, Tackles Made, Tackle Success %, Ruck Retention %, Penalties Conceded, Scrums Won/Lost, Lineouts Won/Lost.

| Stat | Definition |
|---|---|
| Try Assist | The last pass before a try if the try is scored within `ASSIST_WINDOW_S = 5` of that pass |
| Meters Gained | Net distance (meters, along x toward the opposition try line) gained while carrying the ball |
| Carries | Distinct possessions of the ball by a carrier running with it (≥ 1 m) |
| Passes Completed | Passes received by a teammate |
| Tackles Made / Missed | Successful tackles / tackle attempts that fail (evaded or broken) |
| Line Break | A carrier passes the nearest-defender line of the opposition (no defender between the carrier and the try line within `LINE_BREAK_M`) while carrying |
| Turnovers Won | Breakdown turnovers (BRK-04) and intercepted passes won |
| Possession % | Share of live-ball time (incl. ruck recovery) held by the team |
| Territory % | Share of live-ball time with the ball in the opposition half |
| Tackle Success % | Tackles made ÷ (tackles made + missed) |
| Ruck Retention % | Attacking rucks where the attacking team recovers ÷ attacking rucks |
| Minutes Played | Scaled match minutes on the pitch (scaled to a 40-minute half) |

- **STA-01** `StatsTracker` updates on game events only (no per-frame heavy work).
- **STA-02** `match.full_time` carries `playerStats` and `teamStats` for both sides.
- **STA-03** Tests MUST cover stat counts for scripted scenarios (e.g., try with assist, two tackles one missed, a scrum win and loss).

---

## 13. Constants (initial defaults)

| Constant | Default | Notes |
|---|---|---|
| `GODOT_STANDALONE_HALF_S` | 60 | Standalone Godot testing |
| `HALF_LENGTH_SECONDS` (app) | 180 | Options: 120 / 180 / 300 |
| `OVERRUN_MAX_S` | 10 | |
| `FIELD_WIDTH_PX` | `3 × RB_FIELD_ACROSS_PX` | REF-01 (touch to touch) |
| `FIELD_LENGTH_PX` | `RB_FIELD_LONG_PX` | REF-01 (try line to try line, with in-goal) |
| `TURNOVER_HOLD_S` | **1.5** | |
| `BREAKDOWN_RADIUS_M` | 3 | |
| `BRK_MIN_S` / `BRK_TIMEOUT_S` | 0.6 / 6 | |
| `GET_UP_S` | 0.8 | |
| `ROLL_AWAY_S` | 1.5 | |
| `RUCK_CHANNEL_W_M` | 2 | |
| `CPU_PICKUP_DELAY_S` | 0.5–2.0 | Random range |
| `PICKUP_RADIUS`, `TACKLE_RADIUS`, `CATCH_RADIUS` | tune | |
| `PASS_CONE_DEG` | 50 | |
| `PASS_TAP_MAX_S` / `PASS_HOLD_FULL_S` | 0.15 / 0.60 | |
| `PASS_MIN_M` / `PASS_MAX_M` | 5 / 30 | |
| `PASS_FORWARD_TOLERANCE_PX` | ≈ 0.5 m eq. | |
| `JOY_DEADZONE` | 0.2 | |
| `KICK_APEX_HEIGHT_M` | 12 | Same for all arcing kicks |
| `KICK_MAX_RANGE_M` | `25 + 0.45 × kicking` | |
| `CATCH_Z_MAX_M` | 2.5 | |
| `DROP_BOUNCE_S` / `DROP_GOAL_RANGE_M` | 0.35 / 45 | |
| `KO_MIN_DISTANCE_M` | 10 | |
| `CONV_DEFAULT_D_M` / `CONV_MIN_D_M` / `CONV_MAX_D_M` | 12 / 2 / 40 | |
| `PENALTY_GOAL_MAX_RANGE_M` | `30 + 0.3 × kicking` | |
| `PEN_RETREAT_M` | 10 | |
| `SCRUM_BACKLINE_M` | 5 | |
| `OFFSIDE_TOLERANCE_M` | 0.5 | |
| `KICK_CHASE_RADIUS_M` | 10 | |
| `ADVANTAGE_S` / `ADVANTAGE_GAIN_M` | 6 / 10 | |
| `MARK_WINDOW_S` | 1.0 | |
| `SETUP_MAX_S` | 3 | |
| `INJ_COLLISION_DOT` | −0.75 | |
| `INJ_STRENGTH_DIFF` | 25 | |
| `INJ_ROLL` (none/minor/match) | 0.55 / 0.30 / 0.15 | |
| `INJ_SEVERITY` (1/2/3 matches) | 0.60 / 0.30 / 0.10 | |
| `MINOR_KNOCK_S` | 30 | |
| `MAX_SUBS` | 8 | |
| `REST_RECOVERY` | 0.6 | Per tournament round |
| `STAMINA_PENALTY_MIN` | 0.7 | At 0 stamina |
| `POINTS_WIN` / `POINTS_DRAW` / `POINTS_LOSS` | 4 / 2 / 0 | Tournament |
| `BONUS_TRIES_THRESHOLD` / `BONUS_TRIES_POINTS` | 4 / 1 | |
| `BONUS_LOSING_MARGIN` / `BONUS_LOSING_POINTS` | 7 / 1 | |
| `ASSIST_WINDOW_S` | 5 | |

---

## 14. Non-Functional Requirements

- **NFR-01** Cold start to main menu ≤ 4 s; Godot ready ≤ 3 s after entering Match on a mid-range device.
- **NFR-02** App size ≤ 150 MB. Fully offline.
- **NFR-03** Deterministic simulation given `seed` + identical input stream. All gameplay randomness uses a seeded RNG owned by `MatchController`.
- **NFR-04** Accessibility: adjustable control size, colorblind-safe kits (ART-04), no flashing > 3 Hz, `assistedRollAway`.
- **NFR-05** Engine errors surface as `engine.error` and a friendly retry screen.

---

## 15. Milestones and Task Breakdown

Each milestone has exit criteria; finish one (with tests) before the next. **All exit criteria are verified on desktop (Section 4.6) except those tagged [INTEGRATION], which require a native app build and are limited to the checkpoints in DEV-12.**

**M0 — Foundations:** design-value constants (or REF measurements), embedding ADR (including DEV-13), repo scaffolding, CI (lint, typecheck, Jest, GUT), bridge schema + codegen + shared fixtures (DEV-09), **desktop harness** (DEV-01…DEV-08: standalone entry scene, `LocalTransport`, Mock App panel, dev overlay skeleton, scenario runner skeleton, headless runner), `MockGodotBridge` (DEV-10), and a "hello Godot" round trip. *Exit:* the round trip works **on desktop standalone** with the Mock App panel and headless GUT passes; **[INTEGRATION]** one local dev build on iOS (and Android if feasible) shows the Godot view inside Expo and `engine.ready` reaches TypeScript.

**M1 — Pitch and Camera:** horizontal pitch to spec (all markings, posts, in-goal), `Camera2D` with look-ahead, coordinate helpers, constants, debug meter grid. *Exit:* FLD-01…FLD-14 checklist; automated test of marking positions from constants.

**M2 — Players and Controls:** player entity, 15 positions per team, 8-direction sprites and palette swap, joystick + buttons, user marker and off-screen arrow, Y-sorting, attributes (incl. Agility). *Exit:* both teams on the pitch; user runs at 60 FPS.

**M3 — Ball, Passing, Kicking:** two-node ball and shadow, trajectory overlay, oscillating meter, hold-to-charge, bounce/touch/in-goal detection, `PassingSystem` (all PAS tests), catching. *Exit:* PAS tests green; every kick mode functions and scores through the posts correctly.

**M4 — Tackle, Breakdown, Recovery:** `TackleSystem`, ground states, rolling away, `PICK UP` flow, 9/10 recovery, breakdown counts, 1.5 s turnover. *Exit:* scenario tests (9 recovers; 9 tackled → 10 recovers; `N_def > N_att` for 1.5 s turns over; count dips at 1.4 s resets).

**M5 — Match Flow:** state machine, running clock, scoring (try dive, user-kicked conversion perpendicular to the try line, drop goal with bounce), kickoffs, drop-outs, lineouts, formations, half-time/full time, extra time and shootout. *Exit:* full match playable; 100-match seeded headless soak with no soft-locks.

**M6 — Referee, Penalties, Scrums:** `RefereeManager` (INF-01…INF-12), advantage, penalty/free-kick menus (kick at goal, territory, tap, scrum), marks, scrums, penalty goals. *Exit:* scenario fixtures for every infraction, advantage gained/lost, each penalty option, scrum win/lose.

**M7 — AI Positioning, Injuries, Subs, Fatigue:** full Section 9 AI, collision injury system, tactical/substitution menu, fatigue and stamina model. *Exit:* AI soak shows plausible scorelines (20–60 total points average) and sane infraction rates; injury/sub scenarios pass.

**M8 — Statistics:** `StatsTracker`, `MatchResult` stats, Stats screen. *Exit:* STA-03 tests green.

**M9 — Tournament and Meta-Game:** `nations.json`, `bracket.json`, fixtures, standings/bonus/tie-breakers, `TournamentSimulator.ts`, lineups screen with avatar/name editor, persistence of squad fatigue/injuries, Exhibition mode. *Exit:* TRN-10 tests green; a full 24-team tournament can be completed; 1,000 seeded simulated tournaments yield valid brackets.

**M10 — Polish:** audio, haptics, pixel-art polish, performance pass, accessibility. *Exit:* Section 16 passes; release builds produced.

---

## 16. Acceptance Criteria (Definition of Done for v1)

1. A user can launch the app, play **Exhibition** and a full **World Cup** to completion with no crashes.
2. The pitch is **horizontal** with try zones at the left and right edges, rugby markings exactly as in 5.2 (solid vs. dashed), width (touch to touch) 3x Retro Bowl's across-field dimension and length equal to Retro Bowl's long dimension.
3. Players wear shirt + shorts with **no helmets**; avatars and names are editable; no real player names.
4. No play-selection UI exists. Play is continuous; whistles occur only for the events in PLY-11, and the clock follows MAT-02.
5. After every tackle, tackler and tackled player stay on the ground until the ball is recovered by the 9 (or 10 if the 9 was tackled); the user's 9 picks up on `PICK UP` and control switches; CPU 9s pick up 0.5–2 s after arriving.
6. A turnover occurs iff defenders in the breakdown outnumber attackers continuously for 1.5 s; the timer resets when the condition breaks.
7. Passes are never forward; the joystick sets direction; hold time sets distance (short tap = nearest eligible).
8. Kickoffs occur at game start, after every score, and at the second half; lineouts follow touch; scrums follow knock-ons; formations are used for all.
9. Scoring: try 5, conversion 2, penalty goal 3, drop goal 3 (bounce required). **User conversions are always user-kicked, from the line perpendicular to the try line through the grounding point, into the field, with no skip.**
10. Infractions work: offside at the ruck, offside in kick chase, not rolling away, knock-on/forward pass → scrum, with advantage played first and the on-screen banner.
11. Penalty options (kick at goal, kick for territory, tap, scrum), marks, and scrums function; stats record scrums and lineouts.
12. Injuries follow INJ-01…07; 8 substitutions available at any stoppage; World Cup injuries sideline players for 1–3 matches; fatigue carries over with recovery.
13. AI positioning matches Section 9 (defended side, echelon, pods, line speed, inside-shoulder lock, pillar and post, backfield pendulum, winger clamp).
14. User marker (ellipse at feet) and off-screen arrow work as specified.
15. All player and team stats in Section 12 are recorded, persisted, and aggregated across a tournament.
16. Tournament: 24 national teams in national colors in 6 pools; 4/2/0 points, +1 for 4+ tries, +1 for losing by ≤ 7; top two plus four best thirds reach the Round of 16 → QF → SF → bronze final → final; bonus-point boundaries verified by tests.
17. Attributes are Speed, Agility, Strength, Tackling, Passing, Kicking, Stamina, each with demonstrable effects.
18. All automated tests pass (Jest, GUT); the 100-match headless soak has zero soft-locks (no state lasting > 30 s without a valid transition).
19. Performance targets (REN-01, NFR-01) are met on a reference mid-range device.
20. The full match, every rule scenario, and the soak test run **on desktop without any app or EAS build** (DEV-01…DEV-09), and the same Godot project runs unchanged inside the app via `NativeTransport`.

---

## 17. Instructions for AI Agents (copy into `AGENTS.md`)

1. **Read this PRD fully before coding.** Cite requirement IDs in commits and PRs.
2. **Work milestone by milestone** (Section 15); do not start one until the previous exit criteria pass.
3. **Never hard-code tunable numbers**; use the constants files.
4. **Write tests first or alongside** for every rule in Section 7 and Section 11.3.
5. **In-match rules live in Godot only.** TypeScript owns app screens, persistence, and the tournament.
6. **Bridge changes** start in `schema/bridge.schema.json`, then regenerate types on both sides.
7. **Orientation is horizontal:** x = along the pitch, y = across it. Use `attackDir`, `ATTACK_SIGN`, and the axis helpers; never assume "up" is forward.
8. **Do not invent features** listed in Section 7.17 or Non-Goals. If something is ambiguous, check Section 18; if still ambiguous, **ask**.
9. **Original assets only.** Emulate Retro Bowl's style; do not copy its assets.
10. **Seeded RNG only** for gameplay randomness.
11. Keep PRs small and vertical (working slice + tests); update `docs/` with ADRs.
12. Provide a short demo note with each milestone PR so the human can verify behavior.

---

## 18. Decisions and Open Questions

### 18.1 Confirmed decisions
| # | Topic | Decision |
|---|---|---|
| 1 | Orientation | **Horizontal**, try zones on the left and right edges |
| 2 | Kept from the earlier PRD | Pitch orientation, Retro Bowl fidelity (inspired-by), Infractions, Scoring, Injuries, User marker, AI positioning, Statistics, Squad features, Exhibition (no weather/pitch conditions) |
| 3 | Attributes | Speed, **Agility**, Strength, Tackling, Passing, Kicking, Stamina |
| 4 | Conversions | User-kicked, no skip, from the line **perpendicular to the try line through the grounding point, into the field of play** |
| 5 | Scoring | Try 5, conversion 2, penalty goal 3, drop goal 3 (**bounce required**, reverses the earlier "no bounce" decision) |
| 6 | Tournament | 24 nations, 6 pools, 4/2/0 + bonus points, Round of 16 (2027 format) |
| 7 | Bench | 8 reserves, 8 substitutions at any stoppage |
| 8 | Players | Fictional, editable names and avatars |
| 9 | Earlier answers still in force | Dead-ball lines drawn; ball dead in-goal → 22 m drop-out; defender auto-select + manual switch; manual ruck joining for the user; evade button; `react-native-godot` embedding with WebView fallback; pass-hold distance for passes and lineouts |

### 18.2 Conflicts between the two PRDs and how they were resolved (please confirm)
| # | Conflict | Resolution |
|---|---|---|
| 10 | "Y-axis 3x" was written for Retro Bowl's vertical field | **Resolved:** the 3x applies to the pitch **width** (touch to touch, now the vertical screen dimension) because Retro Bowl's field is too long and skinny; the try-line-to-try-line length matches Retro Bowl's long dimension (FLD-02/03) |
| 11 | Clock: "only half and injury" vs. earlier "running clock through whistles" | Clock runs through whistles/restarts; **paused only** for half/full time, decision menus, kicks at goal, and the injury substitution prompt (MAT-02) |
| 12 | Injury stops play vs. "stops at the next whistle" | Injured player goes down; play continues to the **next whistle**, then the clock pauses for the substitution prompt (PLY-12, INJ-04) |
| 13 | "Tackler stays down until the ball is recovered" vs. "not rolling away > 1.5 s" | Tackler stays grounded but may **roll away** out of the ruck channel within 1.5 s; the penalty applies only if the tackler still obstructs the scrum-half's route (TKL-10, INF-03); the user's tackler always rolls away automatically (TKL-11) |
| 14 | Forward-pass infraction vs. "passes cannot go forward" | The infraction remains as a safeguard; **knock-ons** (forward spills) are the practical trigger for scrums |
| 15 | Kicking "same as Retro Bowl" vs. the earlier kick spec | Kicking is defined by **Section 7.9** (oscillating meter, hold-to-charge, fixed arc height; grubber is a ground-rolling exception) |
| 16 | "Penalty Kick / Tap / Scrum" | Four options: **Kick at goal, Kick for territory, Tap, Scrum** |
| 17 | Collision-based injuries vs. earlier tackle-based/capped injuries | Collision-based per the earlier PRD; no per-match injury cap; roll odds and severities assumed (INJ-02, INJ-06) |
| 18 | Substitutions injury-only vs. tactical | Tactical and injury subs, up to 8 |

### 18.3 New assumptions (please confirm)
| # | Question | Current assumption |
|---|---|---|
| 19 | Primary goal kicker | Designated in the lineup (default the 10); also takes kickoffs and drop-outs |
| 20 | Short kickoff | Scrum at the center line for the receiving team |
| 21 | Mark | On the full, inside own 22, `MARK` within 1.0 s → free kick (kick/tap/scrum) |
| 22 | Scrum resolution | Probability by pack strength; user scrums add a tap contest (SCM-02/03) |
| 23 | Minor Knock duration | 30 s of match time (scaled from 2 in-game minutes) |
| 24 | Fatigue model | 60% recovery per tournament round (FAT-02); simulated teams have none |
| 25 | Ends at half-time | **Resolved:** teams always switch ends at half-time; no `alwaysAttackRight` option |
| 26 | Drop goal control | Double-tap B within 45 m, bounce delay 0.35 s (SCR-03) |
| 27 | Offside model | "Last played" reference with kick-chase and ruck offside lines (Section 7.12) |
| 28 | Round of 16 bracket, 4+ tries bonus, tie-breakers, knockout draws (extra time then conversion shootout), pool fixture order | Carried over from the previous revision, still in force |

---

*End of PRD.*
