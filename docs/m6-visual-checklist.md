# M6 visual checklist

These were captured with Godot 4.7's desktop renderer at 1920 × 1080 using `godot/scripts/tools/capture_m6_screenshots.gd`. Each view runs a referee fixture from `godot/tests/scenarios/referee/` to a deterministic point.

| Check | Evidence |
|---|---|
| Knock-on: `KNOCK-ON` banner and the persistent `ADVANTAGE HOME` status under the scoreboard (INF-04, INF-10) | ![Advantage](./screenshots/m6/00-knock-on-advantage-banner-and-status.png) |
| Ruck offside lines drawn faintly in each team's colour during the breakdown, `OFFSIDE AT THE RUCK` and advantage (INF-01) | ![Ruck lines](./screenshots/m6/01-ruck-offside-lines-and-referee.png) |
| Whistle: the referee (black kit, shared player sprite sheet) shows the whistle icon and an arm signal toward the team awarded the penalty (INF-11) | ![Referee](./screenshots/m6/02-whistle-referee-arm-signal.png) |
| Penalty options menu (touch buttons, keys 1–4); clock paused (PEN-01, PEN-02); FRM-05 layout behind it | ![Menu](./screenshots/m6/03-penalty-options-menu.png) |
| Tap: the 9 at the mark, defenders at least 10 m back (PEN-01.3, PEN-04, FRM-05) | ![Tap](./screenshots/m6/04-tap-defenders-10m-back.png) |
| Penalty goal in flight from the mark (PEN-01.1) | ![Penalty goal](./screenshots/m6/05-penalty-goal-in-flight.png) |
| Penalty kicked directly to touch: lineout to the kicking team (PEN-01.2, TCH-02) | ![Touch](./screenshots/m6/06-penalty-kicked-to-touch.png) |
| Scrum: 3-4-1 packs bound face to face (ruck_bind pose), backs 5 m back (FRM-04, SCM-02) | ![Scrum](./screenshots/m6/07-scrum-packs-bound.png) |
| Scrum won: the feeding 9 has the ball at the base (SCM-03, SCM-04) | ![Scrum won](./screenshots/m6/08-scrum-won-nine-has-ball.png) |
| `MARK!` after a clean catch on the full inside the catcher's 22 (PEN-03) | ![Mark](./screenshots/m6/09-mark-called.png) |
| Free-kick menu: no kick at goal (PEN-03) | ![Free kick](./screenshots/m6/10-free-kick-options-menu.png) |
| Tackle fumble forward: no breakdown, knock-on and advantage (INF-05, INF-04) | ![Fumble](./screenshots/m6/11-tackle-fumble-knock-on.png) |
| Kick-chase offside: a team-mate ahead of the kicker inside 10 m of the landing (INF-02) | ![Chase](./screenshots/m6/12-kick-chase-offside.png) |

## Notes

- The CPU still stands still in open play (AI is M7). Infractions in these views come from scripted fixture movement, so the referee itself is the same code that runs in Play match.
- The referee reuses the player sprite sheet in a neutral black kit with gold trim; a dedicated look can be painted later.
- The scrum packs reuse the `ruck_bind` pose, as decided by the human.
- Banners and the menu are plain HUD controls; pixel-art styling belongs to M10 polish.
