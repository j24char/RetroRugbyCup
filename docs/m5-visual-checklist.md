# M5 visual checklist

These were captured with Godot 4.7's desktop renderer at 1920 × 1080 using `godot/scripts/tools/capture_m5_screenshots.gd`. Each view runs a match-flow fixture from `godot/tests/scenarios/match_flow/` to a deterministic point.

| Check | Evidence |
|---|---|
| Kickoff formations (FRM-01/02), the kicker at the centre, the user's meter running | ![Kickoff](./screenshots/m5/00-kickoff-formations-and-meter.png) |
| Try dive and grounding, `TRY!` banner, scoreboard with score and clock | ![Try](./screenshots/m5/01-try-dive-banner-scoreboard.png) |
| Conversion on the perpendicular through the grounding point (y = 8), 12 m out, the meter waiting for the user | ![Conversion](./screenshots/m5/02-conversion-perpendicular-spot.png) |
| Carrier steps into touch: `TOUCH` banner | ![Touch](./screenshots/m5/03-touch-banner.png) |
| Lineout formation (FRM-03): two lines about 1 m apart, 5–15 m from touch, hooker on the touchline | ![Lineout](./screenshots/m5/04-lineout-formation.png) |
| Long PASS hold throws to the back jumper | ![Lineout throw](./screenshots/m5/05-lineout-throw-to-back-jumper.png) |
| 22 m drop-out after an open-play kick died in-goal | ![Drop-out](./screenshots/m5/06-22m-drop-out.png) |
| Bounced drop goal scores: `DROP GOAL!` | ![Drop goal](./screenshots/m5/07-drop-goal-banner.png) |
| Half-time | ![Half time](./screenshots/m5/08-half-time.png) |
| Full time with the result | ![Full time](./screenshots/m5/09-full-time-result.png) |
| Knockout conversion shootout from the 22 | ![Shootout](./screenshots/m5/10-shootout-kick.png) |
| The new `dive` animation in all directions (Sprite Viewer, M4/M5 gallery, rightmost column group) | ![Dive](./screenshots/m5/11-dive-animation-all-directions.png) |

## Notes

- The CPU team stands still in open play because real AI is M7. The human chose to bypass the "full match playable" exit criterion. Set pieces (kickoffs, drop-outs, lineout throws, conversions, shootout kicks) are executed for the CPU.
- Banners are plain HUD text for now; pixel-art banner styling belongs to M10 polish.
