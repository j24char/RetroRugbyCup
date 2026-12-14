# M7 visual checklist

These were captured with Godot 4.7's desktop renderer at 1920 × 1080 using `godot/scripts/tools/capture_m7_screenshots.gd`. The AI views run a seeded CPU-vs-CPU match (the soak fixture, seed 3); the injury views run fixtures from `godot/tests/scenarios/injury/`.

| Check | Evidence |
|---|---|
| AI attack shape after a lineout: echelon backline behind the ball, forward pods, defensive line across the pitch (AI-01, AI-04, AI-06, AI-07) | ![Shape](./screenshots/m7/00-ai-attack-shape-and-defensive-line.png) |
| AI ruck: attacking joiners bind from behind, defenders hold the line behind their ruck offside line with pillars either side (AI-06, AI-08, INF-01) | ![Ruck](./screenshots/m7/01-ai-ruck-joiners-pillars-and-line.png) |
| AI kick: receivers under the landing point, onside chasers following (AI-11 contest) | ![Kick](./screenshots/m7/02-ai-kick-receivers-and-chasers.png) |
| Match Injury: the player goes down (`injured_down`) and is out of play (INJ-04) | ![Injury](./screenshots/m7/03-match-injury-player-down.png) |
| Required substitutions menu at the next whistle: injured player in red, reserves listed, match paused (INJ-04, SUB-01, SUB-02) | ![Required](./screenshots/m7/04-required-subs-menu.png) |
| `SUBS n` button at a stoppage, top right (SUB-02) | ![Button](./screenshots/m7/05-subs-button-at-stoppage.png) |
| Tactical menu with the 10 selected; reserves enabled (SUB-01, SUB-03) | ![Tactical](./screenshots/m7/06-tactical-subs-menu-player-selected.png) |
| No reserves left: the injured player leaves, the team plays the lineout with 14 (INJ-05) | ![Short](./screenshots/m7/07-playing-short-lineout.png) |

## Notes

- Banners can linger from the previous fixture in these stills; they clear on their own timer in play.
- The menu is a plain HUD control; pixel-art styling belongs to M10 polish.
