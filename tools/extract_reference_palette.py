"""从参考图提取"色彩气质"维度（只提维度，不复制图像）。

输出 prototype/data/reference_palette.json：
  - per_image: 每张参考图的主色（hex / hsl / 占比）
  - dimensions: 四个维度的色相族（记忆/防御/冲动/关系）
  - ramp: 便于 shader 使用的 4 组三级色阶（deep/mid/hot）
"""
from __future__ import annotations

import colorsys
import json
import pathlib
import struct
import zlib

REFS = pathlib.Path(r"D:\shift-pixel\_scratch\refs")
OUT = pathlib.Path(r"D:\shift-pixel\prototype\data\reference_palette.json")


def load_png(path: pathlib.Path):
    raw = path.read_bytes()
    pos, idat, w, h, ct = 8, b"", 0, 0, 6
    while pos < len(raw):
        ln = struct.unpack(">I", raw[pos:pos + 4])[0]
        typ = raw[pos + 4:pos + 8]
        chunk = raw[pos + 8:pos + 8 + ln]
        if typ == b"IHDR":
            w, h, _bd, ct = struct.unpack(">IIBB", chunk[:10])
        elif typ == b"IDAT":
            idat += chunk
        pos += 12 + ln
    data = zlib.decompress(idat)
    bpp = {0: 1, 2: 3, 4: 2, 6: 4}.get(ct, 4)
    stride = w * bpp
    prev = bytearray(stride)
    px = []
    for y in range(h):
        f = data[y * (stride + 1)]
        line = bytearray(data[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b) & 255
            elif f == 3:
                line[x] = (line[x] + ((a + b) >> 1)) & 255
            elif f == 4:
                pp = a + b - c
                pa, pb, pc = abs(pp - a), abs(pp - b), abs(pp - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        prev = line
        if y % 4 == 0:
            for x in range(0, stride - bpp, bpp * 4):
                px.append((line[x], line[x + 1], line[x + 2]))
    return px, w, h


def load_jpeg(path: pathlib.Path):
    try:
        from PIL import Image  # type: ignore
    except Exception:
        return None, 0, 0
    im = Image.open(path).convert("RGB").resize((96, 96))
    return list(im.getdata()), im.width, im.height


def palette(px, top=6):
    buckets: dict[tuple[int, int, int], int] = {}
    for r, g, b in px:
        k = (r >> 4, g >> 4, b >> 4)
        buckets[k] = buckets.get(k, 0) + 1
    total = max(1, len(px))
    items = []
    for (r4, g4, b4), n in sorted(buckets.items(), key=lambda kv: -kv[1]):
        r, g, b = r4 * 16 + 8, g4 * 16 + 8, b4 * 16 + 8
        hh, ll, ss = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
        items.append({
            "hex": f"#{r:02x}{g:02x}{b:02x}",
            "share": round(n / total, 4),
            "h": round(hh * 360, 1), "s": round(ss, 3), "l": round(ll, 3),
        })
        if len(items) >= top:
            break
    return items


def main() -> int:
    files = {}
    for fp in sorted(REFS.glob("ref_*")):
        if fp.suffix == ".png":
            px, w, h = load_png(fp)
        else:
            px, w, h = load_jpeg(fp)
        if not px:
            continue
        files[fp.name] = {"size": [w, h], "colors": palette(px, 6)}

    # 去重（同一张图在页面里出现两次）
    seen = {}
    for name, info in files.items():
        key = json.dumps(info["colors"][:3], sort_keys=True)
        if key not in seen:
            seen[key] = {"file": name, **info}
    uniq = list(seen.values())
    print(f"unique reference palettes: {len(uniq)}")
    for u in uniq:
        print(" ", u["file"], u["size"], [c["hex"] for c in u["colors"][:4]])

    # 汇总：把偏彩色的色按色相排序，抽 4 个互不相同的色相族
    pool = []
    for u in uniq:
        for c in u["colors"]:
            if c["s"] >= 0.18 and 0.12 <= c["l"] <= 0.86:
                pool.append(c)
    pool.sort(key=lambda c: c["h"])

    # 以 90° 为间隔选四个代表色相（记忆/防御/冲动/关系）
    chosen = []
    targets = [30.0, 195.0, 285.0, 105.0]   # 暖橙 / 青蓝 / 紫 / 草绿
    for t in targets:
        best = min(pool, key=lambda c: min(abs(c["h"] - t), 360 - abs(c["h"] - t))) if pool else None
        chosen.append(best)

    def ramp(base: dict) -> dict:
        h = base["h"] / 360.0
        s = max(0.35, min(0.85, base["s"]))
        return {
            "deep": _hex(colorsys.hls_to_rgb(h, 0.16, s * 0.9)),
            "mid": _hex(colorsys.hls_to_rgb(h, 0.40, s)),
            "hot": _hex(colorsys.hls_to_rgb(h, 0.64, min(0.95, s * 1.15))),
            "source_hex": base["hex"], "hue": base["h"],
        }

    dims = {
        "memory": ramp(chosen[0]),
        "defense": ramp(chosen[1]),
        "impulse": ramp(chosen[2]),
        "relation": ramp(chosen[3]),
    }

    data = {
        "schema": "shift-reference-palette-v1",
        "note": "只提取色彩气质维度，不复制参考图内容；色相位按 90° 间隔取，保证四区可分辨。",
        "source": "deliverables/SHIFT_资产与实机目视确认.html（内嵌参考图）+ docs/10-design/实机展示与资产确认说明.md 的三维度定义",
        "dimensions_of_reference": ["图像/关系信息架构（节点/连线/层级）", "色彩气质（色板）", "空间构图（层叠）"],
        "images": uniq,
        "dimensions": dims,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("wrote", OUT)
    for k, v in dims.items():
        print(f"  {k:9s} deep={v['deep']} mid={v['mid']} hot={v['hot']} (h={v['hue']})")
    return 0


def _hex(rgb) -> str:
    r, g, b = [max(0, min(255, int(round(v * 255)))) for v in rgb]
    return f"#{r:02x}{g:02x}{b:02x}"


if __name__ == "__main__":
    raise SystemExit(main())