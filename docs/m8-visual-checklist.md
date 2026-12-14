# M8 visual checklist

These were captured with Godot 4.7's desktop renderer at 1920 × 1080 using `godot/scripts/tools/capture_m8_screenshots.gd` (seeded CPU-vs-CPU match, seed 1, 60 s halves).

| Check | Evidence |
|---|---|
| F3 during play: live team stats ("so far") and leaders; an empty leader column shows "-" (PRD 12, STA-01) | ![Live](./screenshots/m8/00-live-stats-f3.png) |
| Full time: the panel opens by itself with the final team stats and top 3 for tries, tackles and metres (PRD 12, STA-02) | ![Full time](./screenshots/m8/01-full-time-stats-panel.png) |

## Notes

- The panel is a plain HUD control; pixel-art styling belongs to M10 polish.
- In this lopsided seeded match (24-0) the weaker CPU side misses most tackles, so its tackle success is low.
