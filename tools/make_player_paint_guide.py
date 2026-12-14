#!/usr/bin/env python3
"""Builds the reference images for hand-painting the player sprites (ART-06).

Outputs (in art/players/):
  player_paintable_grid.png   same size as player_paintable.png; frame borders, animation
                              boundaries, the feet row and the shoulder/knee hitbox rows.
                              Use it as a hidden-by-default layer above your art.
  player_paintable_guide.png  a 4x enlarged, labelled map of every animation, direction
                              and palette slot, for reading while you paint.

Only needed again if the frame layout changes. Requires Pillow.
    python3 tools/make_player_paint_guide.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "art" / "players"
FRAME = 50  # keep in sync with MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX
DIRECTIONS = ["N", "NE", "E", "SE", "S"]
# Keep in sync with PlayerPaintSheet.column_layout() / PlayerSpriteFactory.M4_ANIMATIONS.
LAYOUT = [
    ("idle", 4), ("run", 6), ("carry", 6),
    ("kick_punt", 3), ("kick_place", 3), ("kick_drop", 3),
    ("tackle", 3), ("fall_tackled", 4), ("fall_tackler", 4), ("grounded_ruck", 2),
    ("get_up", 3), ("ruck_bind", 2), ("fend", 2), ("sidestep", 3), ("dive", 3),
]
FEET_ROW = 49
HITBOX_TOP_ROW = 25
HITBOX_BOTTOM_ROW = 42
SLOTS = [
    ("outline", "1A1C24"), ("outline_highlight", "9AA4B0"),
    ("hair_1_shadow", "3B2A20"), ("hair_1_base", "6B4A33"), ("hair_1_highlight", "9C7350"),
    ("hair_2_shadow", "5A2E5E"), ("hair_2_base", "8A4A8F"), ("hair_2_highlight", "BF7AC4"),
    ("hair_3_shadow", "1F5C5C"), ("hair_3_base", "2F8F8F"), ("hair_3_highlight", "6FC9C4"),
    ("facial_1_shadow", "6B2020"), ("facial_1_base", "A33838"), ("facial_1_highlight", "D9706A"),
    ("facial_2_shadow", "2E5A2E"), ("facial_2_base", "4C8C4C"), ("facial_2_highlight", "8CC48C"),
    ("skin_shadow", "8A5A3C"), ("skin_base", "C98F66"), ("skin_highlight", "F0C59C"),
    ("primary_shadow", "0E2A6E"), ("primary_base", "1F4FC2"), ("primary_highlight", "6E95F0"),
    ("secondary_shadow", "8C8C80"), ("secondary_base", "C8C8BC"), ("secondary_highlight", "FFFFF0"),
    ("shorts_shadow", "30384A"), ("shorts_base", "4A566E"), ("shorts_highlight", "707E98"),
    ("socks_shadow", "A0A040"), ("socks_base", "E0E070"),
    ("boots_shadow", "7A3E00"), ("boots_base", "B86A10"),
    ("ball_shadow", "B08A2A"), ("ball_base", "D8B450"), ("ball_highlight", "F4DC8C"),
]


def font(size):
    for name in ("DejaVuSans.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "arial.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def animation_starts():
    column = 0
    for name, frames in LAYOUT:
        yield name, column, frames
        column += frames


def make_grid(width, height):
    grid = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(grid)
    starts = {column for _, column, _ in animation_starts()}
    for column in range(width // FRAME):
        x = column * FRAME
        color = (255, 0, 255, 200) if column in starts else (0, 200, 255, 110)
        draw.line([(x, 0), (x, height - 1)], fill=color)
    for row in range(height // FRAME):
        y = row * FRAME
        draw.line([(0, y), (width - 1, y)], fill=(0, 200, 255, 110))
        draw.line([(0, y + FEET_ROW), (width - 1, y + FEET_ROW)], fill=(255, 60, 60, 90))
        for hitbox_row in (HITBOX_TOP_ROW, HITBOX_BOTTOM_ROW):
            for x in range(0, width, 4):
                grid.putpixel((x, y + hitbox_row), (255, 200, 0, 110))
    return grid


def make_guide(sheet):
    scale = 4
    width, height = sheet.size
    label_h, left_w, legend_h = 70, 70, 330
    guide = Image.new("RGBA", (left_w + width * scale, label_h + height * scale + legend_h), (34, 38, 46, 255))
    art = sheet.resize((width * scale, height * scale), Image.NEAREST)
    faded = Image.new("RGBA", art.size, (34, 38, 46, 255))
    faded.alpha_composite(art)
    guide.paste(faded, (left_w, label_h))
    draw = ImageDraw.Draw(guide)
    title, small = font(22), font(15)
    for name, column, frames in animation_starts():
        x0 = left_w + column * FRAME * scale
        x1 = x0 + frames * FRAME * scale
        draw.rectangle([x0, 6, x1 - 2, label_h - 8], outline=(255, 0, 255, 255), width=2)
        draw.text((x0 + 8, 12), name, fill=(255, 255, 255, 255), font=title)
        draw.text((x0 + 8, 40), "columns %d-%d" % (column, column + frames - 1), fill=(190, 200, 210, 255), font=small)
        for frame in range(frames):
            draw.text((x0 + frame * FRAME * scale + 4, label_h + 2), str(frame + 1), fill=(255, 255, 0, 255), font=small)
    for row, direction in enumerate(DIRECTIONS):
        y = label_h + row * FRAME * scale
        draw.text((12, y + FRAME * scale // 2 - 12), direction, fill=(255, 255, 255, 255), font=title)
        draw.line([(left_w, y), (guide.width, y)], fill=(0, 200, 255, 255))
        feet = y + FEET_ROW * scale + scale // 2
        draw.line([(left_w, feet), (guide.width, feet)], fill=(255, 60, 60, 160))
    for column in range(width // FRAME + 1):
        x = left_w + column * FRAME * scale
        draw.line([(x, label_h), (x, label_h + height * scale)], fill=(0, 200, 255, 255))
    top = label_h + height * scale + 16
    draw.text((left_w, top), "Palette slots (paint only with these colours; player_palette.gpl has them by name). "
              "SW, W and NW are mirrored automatically from SE, E and NE. %d x %d frames. Red line = feet row %d (every "
              "frame's lowest pixel). Yellow dots on the grid layer = shoulder/knee hitbox rows %d and %d."
              % (FRAME, FRAME, FEET_ROW, HITBOX_TOP_ROW, HITBOX_BOTTOM_ROW),
              fill=(255, 255, 255, 255), font=small)
    swatch = 26
    per_row = 6
    for index, (name, hex_color) in enumerate(SLOTS):
        col, row = index % per_row, index // per_row
        x = left_w + col * 640
        y = top + 34 + row * (swatch + 12)
        draw.rectangle([x, y, x + swatch, y + swatch], fill="#" + hex_color, outline=(255, 255, 255, 255))
        draw.text((x + swatch + 10, y + 4), "%02d %s  #%s" % (index + 1, name, hex_color), fill=(230, 235, 240, 255), font=small)
    return guide


def main():
    sheet = Image.open(ART / "player_paintable.png").convert("RGBA")
    make_grid(*sheet.size).save(ART / "player_paintable_grid.png")
    make_guide(sheet).save(ART / "player_paintable_guide.png")
    print("Wrote", ART / "player_paintable_grid.png", "and", ART / "player_paintable_guide.png")


if __name__ == "__main__":
    main()
