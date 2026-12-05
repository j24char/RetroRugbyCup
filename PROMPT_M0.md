You are building **Retro Rugby Cup**, a 2D Retro Bowl-inspired horizontal rugby union game. Your source of truth is `PRD.md`. Your working rules are in `AGENTS.md`. **Read both completely before writing any code.**

## Goal

Complete **Milestone M0 (Foundations)** from PRD Section 15. This milestone contains **no gameplay**. It proves the toolchain end to end: an Expo (TypeScript) app embeds a Godot 4 view, and the two sides exchange typed messages in both directions.

## Tasks

Do these in order. Open one PR (or one commit group) per task.

### 1. Repo scaffolding
- Create the structure in PRD 4.3: `app/`, `godot/`, `schema/`, `docs/{reference,adr}/`, `tools/`.
- `app/`: Expo + TypeScript (`strict: true`), ESLint + Prettier, Jest. Use a **development build** setup (Expo prebuild / `expo-dev-client`), not Expo Go.
- `godot/`: Godot 4.x project (`project.godot`) with 2D defaults and **nearest-neighbor** texture filtering (PRD REN-02). Create the empty folders from PRD 4.3 and a `constants.gd` stub at `godot/scripts/config/constants.gd`.
- Add `docs/PROGRESS.md` (milestone checklist from PRD Section 15) and `docs/THIRD_PARTY.md`.

### 2. Reference analysis (`docs/reference/retrobowl-analysis.md`)
Per PRD Section 3 (REF-01, REF-02):
- Measure Retro Bowl: `RB_FIELD_ACROSS_PX` (across-field, the skinny dimension), `RB_FIELD_LONG_PX` (end zone to end zone, including end zones), sprite height/width, joystick size and position, HUD element sizes.
- Sample a reference color palette.
- Record the derived Retro Rugby Cup values: `FIELD_WIDTH_PX = 3 × RB_FIELD_ACROSS_PX` (touch to touch) and `FIELD_LENGTH_PX = RB_FIELD_LONG_PX` (try line to try line, with in-goal), plus `PX_PER_METER_X = FIELD_LENGTH_PX / 120` and `PX_PER_METER_Y = FIELD_WIDTH_PX / 70`. Put these in `godot/scripts/config/constants.gd`.
- **If you cannot access retrobowl.org or cannot measure a value, STOP and ask me for screenshots or numbers. Do not guess.**

### 3. Godot embedding decision (`docs/adr/0001-godot-embedding.md`)
Per PRD ARCH-01/02:
- Evaluate embedding Godot in React Native/Expo (e.g., `react-native-godot` through an Expo config plugin and dev build) on **iOS first**, then Android.
- Build a minimal proof of concept that renders a Godot view inside an Expo screen in **landscape**.
- Record in the ADR: the approach chosen, versions, build steps, known issues, license, and why. Also prototype or document the **fallback** (Godot HTML5/WASM in a WebView) and what would trigger switching.
- If native embedding fails, STOP and ask before committing to the fallback.

### 4. Bridge schema and codegen
- Write `schema/bridge.schema.json` defining the commands, events, and core types in PRD 4.5 (`MatchConfig`, `TeamDef`, `PlayerDef`, `MatchResult`, `TeamResult`, and the command/event envelopes). Include `PlayerMatchStats` and `TeamMatchStats` from PRD Section 12 as types (fields only for now).
- Add a codegen script in `tools/` (`npm run gen:bridge`) that produces:
  - `app/src/types/bridge.ts` (TypeScript types)
  - a GDScript counterpart (e.g., `godot/scripts/bridge/bridge_types.gd`) with typed classes or validators
- Add a Jest test that validates sample messages against the schema.

### 5a. Desktop harness 
Implement PRD Section 4.6 so Godot is fully testable on desktop with no app or EAS build:
- `scenes/dev/DevMain.tscn` (dev menu: Play match, Scenarios, Sim headless) and `godot/data/dev/sample_match_config.json` (two sample teams, 15 starters + 8 reserves, fixed seed).
- `BridgeAPI.gd` as an interface with `LocalTransport` (desktop) and a stub `NativeTransport`; a **Mock App panel** that sends `match.start/pause/resume/quit` and shows events and the final `MatchResult` JSON.
- Mouse-emulated touch, keyboard input, window-size presets (19.5:9 and 16:9).
- Dev overlay skeleton (`F1`) with state name, clock, time scale, pause/step; scenario runner skeleton that loads a JSON fixture and is also used by GUT; headless runner (`godot --headless`) with a `--fast=N` flag.
- `schema/fixtures/*.json` sample messages validated by **both** Jest and GUT; `MockGodotBridge` in `app/src/bridge/` so Expo screens work without Godot.
- Document desktop commands in `AGENTS.md`.

### 5. "Hello Godot" round trip
Implement the thinnest possible slice using the real architecture:
- `app/src/bridge/GodotBridge.ts`: typed `send(command)` and `onEvent(handler)`.
- `godot/scripts/bridge/BridgeAPI.gd`: receives commands, emits events.
- Godot scene: a horizontal strip placeholder (a colored rectangle with a solid halfway line and a dashed 10 m line using the PRD axis helpers) and a simple bouncing ball placeholder.
- Round trip: Godot emits `engine.ready` on load → TS shows it on screen. TS sends `match.start` with a tiny sample `MatchConfig` → Godot acknowledges by emitting a `match.stats` event with dummy values and changing the placeholder (e.g., displays the team names). TS sends `match.pause`/`match.resume` and Godot pauses/resumes the ball.
- Landscape lock for the match screen.

### 6. CI and tooling
- CI (GitHub Actions or equivalent) that runs: TS lint, typecheck, Jest; schema codegen drift check (fails if generated files are stale); GUT tests (add at least one trivial GUT test, e.g., axis helper conversions: `m_to_px_x(120) == FIELD_LENGTH_PX`).
- Add `m_to_px_x()`, `m_to_px_y()`, and `m_to_px_dir()` helpers in Godot with GUT tests.
- Update the **Commands** section of `AGENTS.md` with the real, working commands.

## Constraints
- Follow `AGENTS.md` (constants file, no inline tunables, typed GDScript, TS `strict`, small PRs, requirement IDs in commits).
- Do **not** implement players, rules, AI, or any gameplay. Do **not** add features from PRD 7.17 or the Non-Goals.
- Original assets only; placeholders are fine (colored rectangles).
- Record any third-party dependency and its license in `docs/THIRD_PARTY.md`.

## Exit criteria (all must be true)
- App builds and runs as a dev build on **iOS and Android** (or you have documented exactly what blocked Android and asked me).
- A Godot view renders inside the Expo app in landscape.
- `engine.ready` reaches TypeScript; `match.start`, `match.pause`, `match.resume` reach Godot and visibly change the scene; `match.stats` returns to TypeScript.
- Bridge types are generated from `schema/bridge.schema.json` for both sides and drift is checked in CI.
- Lint, typecheck, Jest, and GUT all pass in CI.
- `docs/reference/retrobowl-analysis.md`, `docs/adr/0001-godot-embedding.md`, `docs/PROGRESS.md`, and `AGENTS.md` Commands are complete.

## When you finish, report
1. What you built (by task number) and the requirement IDs covered.
2. The exact commands to run the app, the tests, and codegen.
3. The measured Retro Bowl values and the derived field constants.
4. The embedding decision and any risks for later milestones.
5. Open questions or PRD ambiguities you found. Do not start M1 until I confirm.
