"""Five square theme icons for the player's move families.

Design rule (from the brief): a square plate, flat poster look, built from
positivity/negativity + stacking + abstract geometry, with an obvious theme
colour. Positivity reads as rounded forms and warm-cool balance; negativity as
sharp angles and heavier contrast; stacking is drawn as offset duplicate plates.

  gentle   温和   warm green, rounded, plates settling into each other
  forceful 激进   red, hard chevrons driving outward, plates slamming
  deceive  蒙骗   violet, one plate sliding over another to hide it
  defense  针对防御 blue, a hexagon with a peeled corner showing the layer under
  probe    试探   slate, a dashed ring closing in on a dot
"""
import math
import os

from PIL import Image, ImageDraw

SIZE = 96
SS = 4
OUT = os.path.join("deliverables", "move_icons")

THEME = {
    "gentle": (86, 168, 122),
    "forceful": (198, 74, 62),
    "deceive": (120, 96, 176),
    "defense": (74, 130, 178),
    "probe": (150, 146, 132),
}


def _plate(d, s, fill, inset, corner, outline=None):
    d.rounded_rectangle([inset, inset, s - inset, s - inset], radius=corner,
                        fill=fill, outline=outline, width=int(s * 0.03))


def _dark(c, k=0.62):
    return (int(c[0] * k), int(c[1] * k), int(c[2] * k))


def _light(c, k=0.35):
    return (int(c[0] + (255 - c[0]) * k), int(c[1] + (255 - c[1]) * k),
            int(c[2] + (255 - c[2]) * k))


def draw(kind: str) -> Image.Image:
    s = SIZE * SS
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = THEME[kind]
    pad = s * 0.06
    corner = int(s * 0.14)

    # 底板：主题色，圆角随"正负性"变化
    if kind == "forceful":
        corner = int(s * 0.03)
    _plate(d, s, c + (255,), pad, corner)

    # 堆叠层：偏移的暗色板，表现"层"
    if kind in ("gentle", "deceive", "defense"):
        off = s * 0.055
        layer = _dark(c, 0.78) + (255,)
        d.rounded_rectangle([pad + off, pad + off, s - pad - off, s - pad - off],
                            radius=corner, fill=None,
                            outline=layer, width=int(s * 0.018))

    ink = (255, 255, 255, 240)
    sub = _light(c, 0.55) + (255,)
    cx, cy = s / 2.0, s / 2.0

    if kind == "gentle":
        # 一个圆被一道弧托住：支撑 / 正性，没有尖锐角度
        r = s * 0.155
        d.ellipse([cx - r, cy - r * 1.55, cx + r, cy + r * 0.45], fill=ink)
        d.arc([cx - s * 0.30, cy - s * 0.12, cx + s * 0.30, cy + s * 0.34],
              20, 160, fill=sub, width=int(s * 0.055))
    elif kind == "forceful":
        # 一支粗重的箭头 + 两道推进线：负性，压迫感
        d.polygon([(cx - s * 0.10, cy - s * 0.22), (cx - s * 0.10, cy + s * 0.22),
                   (cx + s * 0.26, cy)], fill=ink)
        d.rectangle([cx - s * 0.30, cy - s * 0.075, cx - s * 0.13, cy + s * 0.075],
                    fill=ink)
        d.rectangle([cx - s * 0.30, cy - s * 0.20, cx - s * 0.22, cy - s * 0.09],
                    fill=sub)
        d.rectangle([cx - s * 0.30, cy + s * 0.09, cx - s * 0.22, cy + s * 0.20],
                    fill=sub)
    elif kind == "deceive":
        # 一张压住另一张：隐瞒
        w = s * 0.34
        d.rectangle([cx - w * 1.15, cy - w * 0.85, cx + w * 0.25, cy + w * 0.55],
                    outline=ink, width=int(s * 0.028))
        d.rectangle([cx - w * 0.25, cy - w * 0.35, cx + w * 1.15, cy + w * 0.95],
                    fill=sub, outline=ink, width=int(s * 0.028))
        d.line([(cx - w * 0.9, cy + w * 0.75), (cx + w * 0.9, cy - w * 0.55)],
               fill=ink, width=int(s * 0.03))
    elif kind == "defense":
        # 六边形 + 掀开的一角，露出底下
        pts = []
        for i in range(6):
            a = 2 * math.pi * i / 6 - math.pi / 2
            pts.append((cx + s * 0.26 * math.cos(a), cy + s * 0.26 * math.sin(a)))
        d.polygon(pts, fill=ink)
        d.polygon([(cx + s * 0.02, cy - s * 0.20), (cx + s * 0.30, cy - s * 0.06),
                   (cx + s * 0.02, cy + s * 0.04)], fill=sub)
        d.line([(cx - s * 0.26, cy + s * 0.02), (cx - s * 0.05, cy + s * 0.16),
                (cx + s * 0.10, cy + s * 0.02)], fill=c + (255,),
               width=int(s * 0.030))
    else:  # probe
        # 虚线环 + 中心点：观察/试探
        r = s * 0.24
        for i in range(12):
            a0 = 2 * math.pi * i / 12
            a1 = a0 + math.pi / 12 * 1.05
            d.arc([cx - r, cy - r, cx + r, cy + r],
                  math.degrees(a0), math.degrees(a1), fill=ink,
                  width=int(s * 0.032))
        d.ellipse([cx - s * 0.055, cy - s * 0.055, cx + s * 0.055, cy + s * 0.055],
                  fill=ink)

    return im.resize((SIZE, SIZE), Image.LANCZOS)


KINDS = ["gentle", "forceful", "deceive", "defense", "probe"]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for k in KINDS:
        p = os.path.join(OUT, "mv_%s.png" % k)
        draw(k).save(p)
        print("wrote", p)
