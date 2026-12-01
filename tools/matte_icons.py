"""Matte product-shot icons: studio background -> transparent, trimmed, resized.

No extra dependencies beyond Pillow. The background in these renders is a smooth
neutral grey with a soft vignette, so a border flood fill with a tolerance plus a
hole-filling pass is enough and keeps the object's own grey highlights intact
(they are not connected to the border).

Usage:
  python tools/matte_icons.py --in deliverables/icons_raw --out deliverables/icons \
      --size 256 --pad 8
"""
import argparse
import os
from collections import deque

from PIL import Image, ImageEnhance, ImageFilter


def flood_bg(im: Image.Image, tol: int = 34) -> Image.Image:
    """Return an L-mode mask: 255 = keep (object), 0 = background."""
    w, h = im.size
    px = im.load()
    # 以边框像素的中位色作为背景基准
    border = []
    for x in range(0, w, max(1, w // 64)):
        border.append(px[x, 0][:3])
        border.append(px[x, h - 1][:3])
    for y in range(0, h, max(1, h // 64)):
        border.append(px[0, y][:3])
        border.append(px[w - 1, y][:3])
    border.sort(key=lambda c: c[0] + c[1] + c[2])
    base = border[len(border) // 2]

    def close(c):
        return (abs(c[0] - base[0]) + abs(c[1] - base[1]) + abs(c[2] - base[2])) <= tol * 3

    seen = bytearray(w * h)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            i = y * w + x
            if not seen[i] and close(px[x, y][:3]):
                seen[i] = 1
                dq.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            i = y * w + x
            if not seen[i] and close(px[x, y][:3]):
                seen[i] = 1
                dq.append((x, y))
    while dq:
        x, y = dq.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h:
                i = ny * w + nx
                if not seen[i] and close(px[nx, ny][:3]):
                    seen[i] = 1
                    dq.append((nx, ny))

    mask = Image.new("L", (w, h), 255)
    mp = mask.load()
    for y in range(h):
        row = y * w
        for x in range(w):
            if seen[row + x]:
                mp[x, y] = 0
    # 填掉物体内部被误判为背景的小孔（闭运算）
    mask = mask.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.MinFilter(9))
    # 边缘羽化
    mask = mask.filter(ImageFilter.GaussianBlur(1.1))
    return mask



def matte_white(im: Image.Image, thr: int = 236) -> Image.Image:
    """Key near-white background from the borders. Returns an L mask."""
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    dq = deque()

    def is_bg(x, y):
        r, g, b = px[x, y][:3]
        return r >= thr and g >= thr and b >= thr

    for x in range(w):
        for y in (0, h - 1):
            i = y * w + x
            if not seen[i] and is_bg(x, y):
                seen[i] = 1
                dq.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            i = y * w + x
            if not seen[i] and is_bg(x, y):
                seen[i] = 1
                dq.append((x, y))
    while dq:
        x, y = dq.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h:
                i = ny * w + nx
                if not seen[i] and is_bg(nx, ny):
                    seen[i] = 1
                    dq.append((nx, ny))
    mask = Image.new("L", (w, h), 255)
    mp = mask.load()
    for y in range(h):
        row = y * w
        for x in range(w):
            if seen[row + x]:
                mp[x, y] = 0
    # 保留物体内部：只闭合小孔，不做大半径腐蚀
    mask = mask.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
    mask = mask.filter(ImageFilter.GaussianBlur(0.8))
    return mask



def _components(mask: bytearray, w: int, h: int, connect8: bool = True):
    """Yield lists of pixel indices for each connected region where mask==1."""
    seen = bytearray(w * h)
    if connect8:
        nbrs = ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1))
    else:
        nbrs = ((1, 0), (-1, 0), (0, 1), (0, -1))
    for y0 in range(h):
        for x0 in range(w):
            i0 = y0 * w + x0
            if not mask[i0] or seen[i0]:
                continue
            comp = []
            dq = deque([(x0, y0)])
            seen[i0] = 1
            while dq:
                x, y = dq.popleft()
                comp.append(y * w + x)
                for dx, dy in nbrs:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        j = ny * w + nx
                        if mask[j] and not seen[j]:
                            seen[j] = 1
                            dq.append((nx, ny))
            yield comp


def despeckle(alpha: bytearray, w: int, h: int, min_area: int = 24) -> int:
    """Drop tiny isolated foreground islands (corner debris). Returns count removed."""
    fg = bytearray(w * h)
    for i in range(w * h):
        if alpha[i] > 0:
            fg[i] = 1
    removed = 0
    for comp in _components(fg, w, h, connect8=True):
        if len(comp) < min_area:
            for i in comp:
                alpha[i] = 0
            removed += 1
    return removed


def harden_alpha(alpha: bytearray, lo: float = 0.35, hi: float = 0.90) -> None:
    """Kill the semi-transparent halo: <lo -> 0, >hi -> 255, linear between."""
    lo_v = lo * 255.0
    hi_v = hi * 255.0
    span = max(1.0, hi_v - lo_v)
    for i in range(len(alpha)):
        v = float(alpha[i])
        if v <= lo_v:
            alpha[i] = 0
        elif v >= hi_v:
            alpha[i] = 255
        else:
            alpha[i] = int((v - lo_v) / span * 255.0)


def matte_white2(im: Image.Image, thr: int = 250, pure: int = 248,
                 spread: int = 6, fill_bright: bool = True,
                 despeckle_min: int = 60) -> Image.Image:
    """Border flood fill + classified enclosed holes + edge cleanup."""
    w, h = im.size
    px = im.load()
    n = w * h

    def is_border_bg(x, y):
        r, g, b = px[x, y][:3]
        return r >= thr and g >= thr and b >= thr

    def is_pure(x, y):
        r, g, b = px[x, y][:3]
        return min(r, g, b) >= pure and (max(r, g, b) - min(r, g, b)) <= spread

    # 1) 外侧背景：从画布边界 flood fill
    bg = bytearray(n)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            i = y * w + x
            if not bg[i] and is_border_bg(x, y):
                bg[i] = 1
                dq.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            i = y * w + x
            if not bg[i] and is_border_bg(x, y):
                bg[i] = 1
                dq.append((x, y))
    while dq:
        x, y = dq.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h:
                i = ny * w + nx
                if not bg[i] and is_border_bg(nx, ny):
                    bg[i] = 1
                    dq.append((nx, ny))

    # 2) 被围住的纯白 = 候选孔洞
    enclosed = bytearray(n)
    for y in range(h):
        row = y * w
        for x in range(w):
            i = row + x
            if not bg[i] and is_pure(x, y):
                enclosed[i] = 1

    # 3) 分类：亮面缺口填白，其余保持透明
    fill = bytearray(n)
    filled = 0
    kept = 0
    for comp in _components(enclosed, w, h, connect8=False):
        area = len(comp)
        if area < 40:
            continue
        xs = [i % w for i in comp]
        ys = [i // w for i in comp]
        bw = max(xs) - min(xs) + 1
        bh = max(ys) - min(ys) + 1
        elong = float(max(bw, bh)) / float(max(1, min(bw, bh)))
        # 孔边亮度：沿轮廓向外探 2-3 px 取非纯白像素
        tot = 0.0
        cnt = 0
        step = max(1, area // 140)
        for k in range(0, area, step):
            i = comp[k]
            x, y = i % w, i // w
            for ox, oy in ((2, 0), (-2, 0), (0, 2), (0, -2), (3, 0), (-3, 0)):
                nx, ny = x + ox, y + oy
                if 0 <= nx < w and 0 <= ny < h and not is_pure(nx, ny):
                    r, g, b = px[nx, ny][:3]
                    tot += (r + g + b) / 3.0
                    cnt += 1
        lum = tot / cnt if cnt else 0.0
        # 极小孔一律当抠图瑕疵填掉（针孔），否则满是麻点；
        # 其余再按"亮面 + 不细长"判定
        tiny = area < 400
        bright = fill_bright and lum >= 235.0 and elong <= 2.2
        if tiny or bright:
            for i in comp:
                fill[i] = 1
            filled += 1
        else:
            kept += 1

    # 4) alpha：背景与未填的孔为 0，其余不透明
    alpha = bytearray(n)
    for i in range(n):
        if bg[i]:
            alpha[i] = 0
        elif enclosed[i]:
            alpha[i] = 255 if fill[i] else 0
        else:
            alpha[i] = 255

    removed = despeckle(alpha, w, h, despeckle_min)
    harden_alpha(alpha)

    mask = Image.frombytes("L", (w, h), bytes(alpha))
    mask = mask.filter(ImageFilter.GaussianBlur(0.4))
    if filled or kept or removed:
        print("    holes filled=%d kept=%d  despeckled=%d" % (filled, kept, removed))
    return mask


def outline(im: Image.Image, col=(20, 24, 28), width: int = 2) -> Image.Image:
    """1-2px dark rim derived from the alpha edge — the poster look."""
    a = im.getchannel("A").filter(ImageFilter.GaussianBlur(0.8))
    outer = a.filter(ImageFilter.MaxFilter(width * 2 + 1))
    inner = a.filter(ImageFilter.MinFilter(width * 2 + 1))
    ring = Image.eval(outer, lambda v: 255 if v > 40 else 0)
    hole = Image.eval(inner, lambda v: 255 if v > 40 else 0)
    ring = Image.composite(ring, Image.new("L", im.size, 0), hole.point(lambda v: 255 - v))
    layer = Image.new("RGBA", im.size, (col[0], col[1], col[2], 255))
    layer.putalpha(ring)
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.alpha_composite(layer)
    out.alpha_composite(im)
    return out


def stylise(im: Image.Image, colors: int = 6) -> Image.Image:
    """Flatten to flat poster art: median denoise, palette reduce, then outline."""
    rgb = im.convert("RGB")
    rgb = rgb.filter(ImageFilter.MedianFilter(3))
    q = rgb.quantize(colors=colors, method=Image.MEDIANCUT, dither=Image.NONE)
    flat = q.convert("RGB")
    # 减色后偏灰，补一点饱和，让平面招贴不至于发闷
    flat = ImageEnhance.Color(flat).enhance(1.22)
    out = flat.convert("RGBA")
    out.putalpha(im.getchannel("A"))
    return out


def process(src: str, dst: str, size: int, pad: int, mode: str = "white",
            poster: bool = False, fill_bright: bool = True) -> None:
    im = Image.open(src).convert("RGBA")
    alpha = matte_white2(im, fill_bright=fill_bright) if mode == "white" \
        else flood_bg(im)
    im.putalpha(alpha)
    if poster:
        im = stylise(im)
    bbox = im.split()[3].getbbox()
    if bbox:
        im = im.crop(bbox)
    # 等比缩放到 size - 2*pad，居中放进 size 画布
    inner = max(8, size - pad * 2)
    im.thumbnail((inner, inner), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(im, ((size - im.width) // 2, (size - im.height) // 2), im)
    if poster:
        canvas = outline(canvas)
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    canvas.save(dst)
    hist = canvas.getchannel("A").histogram()
    cov = sum(hist[13:]) / float(size * size)
    print("matte %-14s -> %s  coverage=%.1f%%" % (os.path.basename(src), dst, cov * 100))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--in", dest="src_dir", required=True)
    ap.add_argument("--out", dest="dst_dir", required=True)
    ap.add_argument("--size", type=int, default=256)
    ap.add_argument("--pad", type=int, default=8)
    ap.add_argument("--mode", default="white", choices=["white", "grey"])
    ap.add_argument("--poster", action="store_true")
    ap.add_argument("--no-fill-bright", action="store_true")
    a = ap.parse_args()
    n = 0
    for fn in sorted(os.listdir(a.src_dir)):
        if not fn.lower().endswith(".png"):
            continue
        process(os.path.join(a.src_dir, fn),
                os.path.join(a.dst_dir, fn), a.size, a.pad, a.mode, a.poster,
                not a.no_fill_bright)
        n += 1
    print("done:", n)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
