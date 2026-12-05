# ADR 0002: Fixed-Step Player Movement

- Status: Accepted for M2
- Date: 2026-12-01
- Requirements: `NFR-03`, `ATT-02`, `INP-04`, `DEV-08`

## Context

M2 introduces player movement and input replay. The movement model needs repeatable, testable updates independent of render frame rate, while remaining callable from GUT scenarios and the replay harness.

## Decision

Run player and match input updates in Godot's fixed physics loop at 60 ticks per second. Keep attribute, acceleration, turn, speed-cap, and stamina calculations in the pure `MovementModel.simulate_step` function, which receives the current velocity, command, attributes, stamina, and fixed-step delta. `MatchController` owns the match seed and advances the same command stream for live and replay input.

Player positions are continuous world coordinates and are not snapped to the pixel-art grid. Sprite frames are nearest-neighbor and feet-anchored; movement remains in isotropic px/s while field-rule distances use the pitch meter helpers.

## Consequences

- Tests can drive movement with explicit fixed deltas and compare final positions for repeated input streams.
- Rendering frame rate does not choose the number of simulation updates.
- Equal px/s means different m/s on each pitch axis because `FLD-04` uses 24 px/m along x and 14 px/m along y.
- Movement tuning remains explicit in `godot/scripts/config/constants.gd`.
