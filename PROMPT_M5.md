# RetroRugbyCup — M5 status (2026-12-07)

**State:** M5 (match flow, scoring, restarts, clock) is implemented and synced to `C:\Users\justi\Documents\Projects\RetroRugbyCup`. Nothing has been committed to git. M6 has not been started; it waits for the user's go-ahead.

## Built
- `MatchFlow` with 17 match states and a full transition table.
- `MatchClock`: overrun capped at 10 s, extra time, and a clock that starts at the kickoff strike.
- `Scoreboard`, including the shootout (3 kicks each, then sudden death).
- `MatchHud` banners and score.
- Kickoffs and drop-outs, with formation JSONs. Setup is capped at 3 s.
- Tries with a dive animation, then conversions from the perpendicular spot. The clock is frozen during the conversion and the user can't skip it.
- Touch → lineouts: three jumpers with a win probability, and the 9 receives.
- Dead-ball → drop-out. Short kickoffs go to a scrum stub.
- Drop goals.
- Half-time switches ends. Full-time produces a `MatchResult` and writes `last_result.json`.
- Knockouts: sudden-death extra time, then the shootout.
- F5–F8 cheats.
- 28 match-flow fixtures and 12 screenshots in `docs/screenshots/m5`.

## Playtest fixes after M5 (synced)
- **Player heads had holes.**
  - Cause: unselected hairstyle and facial-hair pixels rendered transparent.
  - Fix: the head is now a solid rounded rectangle. Optional layers sit inside the face and never overlap each other, and the shader shows hidden layers as skin. The atlas was regenerated.
- **Ball spin.** The ball spins only while it is travelling after a kick (`Ball.mark_kicked()`) and stops spinning when it comes to rest. Passes, throws, spills and a still ball never spin.
- **Tests:** `test_ball_spin_and_head_sprites.gd`.

## Verification
- 149 GUT tests pass.
- 28/28 match-flow fixtures and 34/34 breakdown fixtures pass.
- 100-match soak (seed 1): 0 failures, 257 simulated minutes. 95 matches were decided in regulation and 5 in extra time.

## Decisions made without user input
- **Exit criterion:** the user said to bypass the full-match exit criterion. The automated soak with a temporary `DevMatchAutopilot` replaces it.
- **Ruck flag:** `BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED` stays `false`. This is still the user's decision.
- **Soft lock:** a user PICK UP left unpressed for 6 s now auto-picks up.
- **Other open items** (listed in PROGRESS.md):
  - the scrum is a stub;
  - extra time is first score wins;
  - shootout kick order;
  - touch simplifications;
  - the CPU goal-kick model;
  - `halfLengthSeconds` 60 vs the schema enum.

## Not done
- The native-build checkpoint (DEV-12) needs the user's machine or approval for an EAS build.