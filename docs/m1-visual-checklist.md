# M1 Visual Verification

Screenshots are stored in `docs/screenshots/m1/` and are generated from the desktop Godot pitch-test scene with the automated capture script.

## Requirement checklist

- [x] `FLD-01` Horizontal pitch; x runs along the field and y across it.
- [x] `FLD-02` Touch-to-touch width is 980 world units.
- [x] `FLD-03` Dead-ball-to-dead-ball length is 2880 world units.
- [x] `FLD-04` Non-uniform scale uses 24 x-units/m and 14 y-units/m.
- [x] `FLD-05` Pitch bounds use x = -10..110 m and y = 0..70 m.
- [x] `FLD-06` Attack direction and own/opposition try-line helpers support both directions.
- [x] `FLD-07` Camera keeps full y width in view and scrolls horizontally.
- [x] `FLD-08` / `FLD-09` No requirements with these IDs are present in the current PRD; model and rendering are covered by adjacent marking requirements.
- [x] `FLD-10` No American-football markings are drawn.
- [x] `FLD-11` Dashed line segments use the configured 1 m dash / 1 m gap.
- [x] `FLD-12` Both goal posts are generated from the 35 m center and 5.6 m upright spacing.
- [x] `FLD-13` Alternating grass bands and decorative, non-branded backdrop are drawn.
- [x] `FLD-14` Off-white markings render above grass and below entities.
- [x] `CAM-01` Camera follows a target with smoothed directional look-ahead.
- [x] `CAM-02` Pitch width stays visible; kick-zoom hook is implemented.
- [x] `CAM-03` Layer order is documented in `godot/scripts/match/match_scene.gd`.

## Desktop screenshots

- [x] Full pitch at 16:9 (wide inspection zoom): `01-full-pitch-16-9.png`
- [x] Left in-goal: `02-left-in-goal.png`
- [x] Right in-goal: `03-right-in-goal.png`
- [x] Halfway: `04-halfway.png`
- [x] Touchline close-up: `05-touchline-closeup.png`
- [x] Dashed markings close-up: `06-dashed-lines-closeup.png`
- [x] Goal post: `07-goal-post.png`

The full-field image uses a temporary inspection zoom only; normal camera zoom remains 1.0 and scrolls across the long axis.
Camera follow/look-ahead and aspect-ratio behavior are verified by the `CAM-01`, `CAM-02`, and `FLD-07` GUT tests; still screenshots document the rendered pitch states.
