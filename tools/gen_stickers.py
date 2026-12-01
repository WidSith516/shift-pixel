"""Generate the four severity stickers as flat poster marks.

Shape carries the level (colour-blind safe), colour reinforces it:
  1 circle (yellow)  2 triangle (orange)  3 diamond (red)  4 hexagon+slash (black)

Drawn procedurally rather than generated: at 16-20px a model's detail is
unreliable and the shapes must be identical every run. Each is filled, given a
dark rim and rotated 8 degrees so it reads as a sticker slapped on.
"""
import io
import math
import os

from PIL import Image, ImageDraw

SIZE = 64
SS = 4  # supersample
COLORS = {
    1: (232, 196, 92),
    2: (230, 148, 62),
    3: (216, 78, 72),
    4: (104, 108, 118),
}
OUT_DIR = os.path.join("deliverables", "stickers")


def _poly(cx, cy, r, n, rot=0.0):
    pts = []
    for i in range(n):
        a = rot + 2 * math.pi * i / n - math.pi / 2
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def draw_shape(level: int) -> Image.Image:
    s = SIZE * SS
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = s / 2.0
    r = s * 0.40
    fill = COLORS[level]
    rim = (24, 26, 30, 255)
    lw = int(s * 0.055)

    if level == 1:
        d.ellipse([c - r, c - r, c + r, c + r], fill=fill, outline=rim, width=lw)
    elif level == 2:
        d.polygon(_poly(c, c + r * 0.10, r * 1.14, 3), fill=fill, outline=rim, width=lw)
    elif level == 3:
        d.polygon(_poly(c, c, r * 1.12, 4), fill=fill, outline=rim, width=lw)
    else:
        d.polygon(_poly(c, c, r * 1.08, 6), fill=fill, outline=rim, width=lw)
        # 斜杠：黑色级专用
        d.line([(c - r * 0.62, c - r * 0.62), (c + r * 0.62, c + r * 0.62)],
               fill=(240, 236, 230, 255), width=int(s * 0.075))

    im = im.rotate(8.0, resample=Image.BICUBIC, expand=False)
    return im.resize((SIZE, SIZE), Image.LANCZOS)


def main() -> int:
    os.makedirs(OUT_DIR, exist_ok=True)
    for lvl in (1, 2, 3, 4):
        p = os.path.join(OUT_DIR, "sev%d.png" % lvl)
        draw_shape(lvl).save(p)
        print("wrote", p)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
