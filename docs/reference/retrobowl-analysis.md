# Retro Bowl Reference Analysis

## M0 reference note

The `screenshot.png` supplied during M0 was 1600 × 900. Retro Bowl field/sprite measurements from it were not sufficiently reliable for this milestone. The user approved the M1 design-value table in `PROMPT_M1.md` as authoritative and asked that it replace the provisional M0 dimensions.

The M0 provisional field dimensions (980 × 3200) are superseded. Do not treat them as measured Retro Bowl values.

## M1 design dimensions

| Value | Approved design value |
|---|---:|
| Godot reference size | 1920 × 1080 |
| `ART_PX` | 10 world units per art pixel |
| `FIELD_WIDTH_PX` | 980 |
| `FIELD_LENGTH_PX` | 2880 |
| `PX_PER_METER_X` | 24 |
| `PX_PER_METER_Y` | 14 |

These are stylized Retro Rugby Cup design values, not measurements attributed to Retro Bowl. They are defined in `godot/scripts/config/constants.gd`.

The original joystick size/position and HUD element dimensions remain unavailable and are not required to render the M1 pitch.
