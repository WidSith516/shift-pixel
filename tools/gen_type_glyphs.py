"""Six event-type glyphs, drawn as white line art on transparent.

Composited inside the level shape at ~14px, so each glyph must survive being
tiny: thick strokes, few elements, no interior detail.

  seize 抢物资     two arrows closing on each other
  misread 误读     speech box with a slash through it
  avoid 回避       a path that turns away
  boundary 越界    dashed line with an arrow crossing it
  selfharm 自伤    a vertical line cracked in the middle
  conflict 冲突    a six-spoke burst
"""
import io
import math
import os

from PIL import Image, ImageDraw

SIZE = 64
SS = 4
OUT = os.path.join("deliverables", "stickers")
WHITE = (255, 255, 255, 255)


def _canvas():
    s = SIZE * SS
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im), s


def _arrow(d, x0, y0, x1, y1, w):
    d.line([(x0, y0), (x1, y1)], fill=WHITE, width=w)
    ang = math.atan2(y1 - y0, x1 - x0)
    for sgn in (-1, 1):
        a = ang + sgn * 0.62
        d.line([(x1, y1), (x1 - math.cos(a) * w * 3.4, y1 - math.sin(a) * w * 3.4)],
               fill=WHITE, width=w)


def glyph(kind: str) -> Image.Image:
    im, d, s = _canvas()
    c = s / 2.0
    w = int(s * 0.11)
    L = s * 0.30

    if kind == "seize":
        _arrow(d, c - L * 1.5, c, c - L * 0.25, c, w)
        _arrow(d, c + L * 1.5, c, c + L * 0.25, c, w)
    elif kind == "misread":
        d.rounded_rectangle([c - L * 1.3, c - L, c + L * 1.3, c + L * 0.55],
                            radius=int(s * 0.07), outline=WHITE, width=w)
        d.line([(c - L * 1.4, c + L * 1.15), (c + L * 1.4, c - L * 1.15)],
               fill=WHITE, width=w)
    elif kind == "avoid":
        d.line([(c - L * 1.3, c - L), (c - L * 1.3, c + L * 0.2),
                (c + L * 1.1, c + L * 0.2)], fill=WHITE, width=w, joint="curve")
        _arrow(d, c + L * 0.9, c + L * 0.2, c + L * 1.4, c + L * 0.2, w)
    elif kind == "boundary":
        for y in range(-2, 3):
            d.line([(c, c + y * s * 0.12 - s * 0.03),
                    (c, c + y * s * 0.12 + s * 0.03)], fill=WHITE, width=w)
        _arrow(d, c - L * 1.4, c, c + L * 1.4, c, w)
    elif kind == "selfharm":
        d.line([(c, c - L * 1.3), (c, c - L * 0.25)], fill=WHITE, width=w)
        d.line([(c, c + L * 0.25), (c, c + L * 1.3)], fill=WHITE, width=w)
        d.line([(c - L * 0.45, c - L * 0.08), (c + L * 0.45, c + L * 0.08)],
               fill=WHITE, width=w)
    else:  # conflict
        for i in range(6):
            a = 2 * math.pi * i / 6.0
            d.line([(c + math.cos(a) * s * 0.10, c + math.sin(a) * s * 0.10),
                    (c + math.cos(a) * s * 0.34, c + math.sin(a) * s * 0.34)],
                   fill=WHITE, width=w)

    return im.resize((SIZE, SIZE), Image.LANCZOS)


KINDS = ["seize", "misread", "avoid", "boundary", "selfharm", "conflict"]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for k in KINDS:
        p = os.path.join(OUT, "t_%s.png" % k)
        glyph(k).save(p)
        print("wrote", p)
