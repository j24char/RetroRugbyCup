# M4 visual checklist

These were captured with Godot 4.7's desktop renderer at 1920 × 1080 using `godot/scripts/tools/capture_m4_screenshots.gd`. Each view runs a breakdown fixture from `godot/tests/scenarios/breakdown/` for a fixed number of ticks, so every capture is deterministic. Interactive control is covered separately by the GUT integration tests and the live Breakdown Test.

| Check | Evidence |
|---|---|
| Tackle in progress (lunge, before the contact tick) | ![Tackle lunge](./screenshots/m4/00-tackle-in-progress.png) |
| Both players grounded, ball placed at the tackled player with the offset toward the attackers' own line | ![Both grounded and ball placed](./screenshots/m4/01-both-grounded-ball-placed.png) |
| Breakdown ellipse (3 m circle, an ellipse in px), BP marker, ruck channel, tackler still in the channel | ![Breakdown ellipse and ruck channel](./screenshots/m4/02-breakdown-ellipse-and-ruck-channel.png) |
| Bound players with the N_att/N_def counts, turnover ticks, recoverer, and reason in the dev HUD | ![Bound players and counts](./screenshots/m4/03-bound-players-and-counts.png) |
| Subtle turnover timer bar above the ruck at 1.0 s (60/90 ticks) | ![Turnover bar at 1.0 s](./screenshots/m4/04-turnover-timer-bar-1s.png) |
| Turnover resolving: a defending participant carries, the bound players release, and the grounded pair gets up | ![Turnover resolving](./screenshots/m4/05-turnover-resolving.png) |
| The 9 at the ball with the PICK UP button active (control is on a support player) | ![PICK UP button](./screenshots/m4/06-nine-recovering-pick-up-button.png) |
| The 10 recovers because the 9 was tackled | ![10 recovers](./screenshots/m4/07-ten-recovers-when-nine-tackled.png) |
| Sidestep: the carrier breaks away laterally and the failed tackler stumbles | ![Sidestep](./screenshots/m4/08-sidestep-tackler-stumbles.png) |
| Fend / hand-off (extended arm frame) | ![Fend](./screenshots/m4/09-fend-hand-off.png) |
| Roll-away: the assisted tackler has rolled out of the ruck channel while staying grounded | ![Roll-away](./screenshots/m4/10-roll-away-out-of-channel.png) |
| Shoulders-to-knees hit/collision boxes (Hitboxes toggle), drawn over the sprites | ![Hitboxes](./screenshots/m4/12-hitbox-shoulders-to-knees.png) |
| All eight new animations, all directions (generated, with SW/W/NW mirrors) | ![M4 animations](./screenshots/m4/11-m4-animations-all-directions.png) |

## Notes

- The release-style turnover bar is drawn in the world layer, snapped to the 3 px art grid, and stays unobtrusive. The ellipse, channel, BP cross, recoverer pickup ring, and numeric counts appear only with the dev overlay (F1).
- The tackle and breakdown sprites are rotated, nearest-neighbour versions of the authored poses. Palette indices stay exact, and grounded poses keep their lowest pixel on row 39. They read clearly at 2.0× but are stand-ins for artist frames; see `docs/sprite-spec.md`.
- Name labels overlap when several players stack in a ruck. This is an existing dev-label behaviour and is not changed in M4.
- The visible kick power meter is the existing M3b HUD element.
