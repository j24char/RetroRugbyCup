# M3b visual checklist

Captured with Godot 4.7.2's desktop renderer at 1920 × 1080 using `godot/scripts/tools/capture_m3b_screenshots.gd`. The views are deterministic staging captures; interactive controls are separately covered by the GUT integration tests.

| Check | Evidence |
|---|---|
| Oscillating meter at the sweet spot and marker | ![Power meter near the sweet spot](./screenshots/m3b/00-power-meter-sweet-spot.png) |
| Ground trace, dashed flight arc, and landing ring | ![Kick aim trace and arc preview](./screenshots/m3b/01-aim-trace-and-dashed-arc.png) |
| Hold charge, charge percentage, and live kick-type label | ![Charge meter and chip preview](./screenshots/m3b/02-charge-meter-type-and-arc.png) |
| Touch-finder in flight with full-pitch kick camera | ![Punt in flight with the pitch pulled out](./screenshots/m3b/03-punt-in-flight-kick-camera.png) |
| Low-hop grubber followed by a frictional roll | ![Grubber hopping and rolling](./screenshots/m3b/04-grubber-low-hop-and-roll.png) |
| Short chip uses the fixed 12 m apex | ![Chip flight at the fixed apex](./screenshots/m3b/05-chip-fixed-apex-flight.png) |
| Conversion passes through the right uprights | ![Successful conversion and goal-check diagnostics](./screenshots/m3b/06-conversion-through-posts.png) |
| Goal-plane height below the crossbar is rejected | ![Miss under the crossbar](./screenshots/m3b/07-miss-under-crossbar-debug.png) |
| Drop-goal bounce before the strike meter appears | ![Ball during the drop-goal bounce](./screenshots/m3b/08-drop-goal-bounce.png) |
| Drop-goal meter after the bounce | ![Drop-goal aiming after the bounce](./screenshots/m3b/09-drop-goal-ready-meter.png) |
| Seeded contest and catch/catch-on-full diagnostics | ![Contested catch rolls](./screenshots/m3b/10-contested-catch-rolls.png) |
| Wind-up, contact, and follow-through frames for each kick in all eight directions | ![Kick animation frames](./screenshots/m3b/11-kick-animations-all-directions.png) |

The 15 m chip is visibly a tall lob with the fixed 12 m apex, as required. This is an appearance note, not a rules change; see the proposal in [prd-change-proposals.md](./prd-change-proposals.md).
