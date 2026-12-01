"""渲染真 3D 图谱并生成单文件 HTML。

产物：
  deliverables/graph_3d/*.png
  deliverables/三维图谱.html
"""
from __future__ import annotations

import base64
import json
import pathlib
import re
import struct
import subprocess
import sys
import zlib

ROOT = pathlib.Path(r"D:\shift-pixel")
GODOT = pathlib.Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
OUT = ROOT / "deliverables" / "graph_3d"
HTML = ROOT / "deliverables" / "三维图谱.html"

DIMS = [
    ("m3_memory", "记忆主导", "暖褐", "回忆不走直线：枝向外上方散开，越旧越远越低"),
    ("m3_defense", "防御主导", "青蓝", "话到边界就停：防御悬在枢纽外圈并下沉"),
    ("m3_impulse", "冲动主导", "玫红", "刹不住：枝越过边界，末端鼓大"),
    ("m3_relation", "关系主导", "苔绿", "条条线连着别人：关系落在两枢纽之间的弦上"),
]


def png_stats(raw: bytes) -> dict:
    pos, idat, w, h, ct = 8, b"", 0, 0, 6
    while pos < len(raw):
        ln = struct.unpack(">I", raw[pos:pos + 4])[0]
        typ = raw[pos + 4:pos + 8]
        ch = raw[pos + 8:pos + 8 + ln]
        if typ == b"IHDR":
            w, h, _bd, ct = struct.unpack(">IIBB", ch[:10])
        elif typ == b"IDAT":
            idat += ch
        pos += 12 + ln
    try:
        data = zlib.decompress(idat)
    except Exception:
        return {}
    bpp = 4 if ct == 6 else 3
    stride = w * bpp
    prev = bytearray(stride)
    lit = 0
    tot = 0
    hues = set()
    colors = set()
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
        if y % 3 == 0:
            for x in range(0, stride, bpp * 3):
                r, g, bl = line[x], line[x + 1], line[x + 2]
                tot += 1
                v = (0.2126 * r + 0.7152 * g + 0.0722 * bl) / 255.0
                if v > 0.05:
                    lit += 1
                    mx, mn = max(r, g, bl), min(r, g, bl)
                    if mx > 0 and (mx - mn) / mx > 0.20:
                        hues.add(int(((r * 2 + g * 3 + bl)) % 12))
                colors.add((r >> 4, g >> 4, bl >> 4))
    return {"colors": len(colors), "lit": round(lit / max(tot, 1) * 100, 1), "hue_bins": len(hues)}


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):
        old.unlink()

    r = subprocess.run(
        [str(GODOT), "--path", str(ROOT / "prototype"), "--resolution", "1600x1000",
         "--script", "res://tests/graph_3d_render.gd"],
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=600,
    )
    text = ((r.stdout or "") + "\n" + (r.stderr or "")).replace("\r\n", "\n")
    files: dict[str, dict] = {}
    for line in text.split("\n"):
        if not line.startswith("PAYLOAD "):
            continue
        parts = line.split(" ", 2)
        if len(parts) < 3:
            continue
        key, b64 = parts[1], parts[2]
        try:
            raw = base64.b64decode(b64)
        except Exception:
            continue
        p = OUT / f"{key}.png"
        p.write_bytes(raw)
        st = png_stats(raw)
        files[key] = {"path": p, "bytes": len(raw), **st}
        print(f"saved {key}.png {len(raw)}B lit={st.get('lit')}% colors={st.get('colors')}")

    if not files:
        print("no images; stderr tail:")
        print((r.stderr or "")[-900:])
        return 1

    def b64(k):
        return base64.b64encode(files[k]["path"].read_bytes()).decode("ascii")

    cards = []
    for key, name, hue, read in DIMS:
        c, t = f"{key}_calm", f"{key}_tense"
        if c not in files:
            continue
        pair = ""
        if t in files:
            pair = (f'<div class="pair">'
                    f'<figure><img src="data:image/png;base64,{b64(c)}"><figcaption>稳定</figcaption></figure>'
                    f'<figure><img src="data:image/png;base64,{b64(t)}"><figcaption>紧绷</figcaption></figure>'
                    f'</div>')
        else:
            pair = f'<img src="data:image/png;base64,{b64(c)}">'
        cards.append(f"""
    <section class="card" id="{key}">
      <header><h2>{name}</h2><span class="tag">{hue}</span></header>
      {pair}
      <div class="notes"><div class="row"><b>读法</b><span>{read}</span></div>
      <div class="row meta"><b>实测</b><span>亮部 {files[c]['lit']}% · {files[c]['colors']} 色 · {files[c]['hue_bins']} 色相族</span></div></div>
    </section>""")

    growth = "".join(
        f'<figure><img src="data:image/png;base64,{b64(f"growth_{i}")}"><figcaption>{i}/4</figcaption></figure>'
        for i in range(5) if f"growth_{i}" in files)
    angles = "".join(
        f'<figure><img src="data:image/png;base64,{b64(k)}"><figcaption>{n}</figcaption></figure>'
        for k, n in [("angle_0", "0°"), ("angle_100", "57°"), ("angle_200", "115°"), ("angle_310", "178°")]
        if k in files)

    html = f"""<!doctype html><html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>SHIFT · 三维图谱</title>
<style>
:root{{--bg:#04070a;--panel:#0a1418;--line:#20323a;--text:#e1e3d6;--muted:#8fa3a1}}
*{{box-sizing:border-box}}
body{{margin:0;background:var(--bg);color:var(--text);font-family:"Microsoft YaHei UI",system-ui,sans-serif;line-height:1.7}}
header.top{{padding:36px 40px 18px;border-bottom:1px solid var(--line)}}
h1{{margin:0 0 10px;font-size:28px;color:#cfd8c8;letter-spacing:1px}}
.lede{{color:var(--muted);font-size:14px;max-width:960px}}
.lede b{{color:var(--text)}}
nav{{position:sticky;top:0;background:#04070aee;backdrop-filter:blur(8px);padding:10px 40px;border-bottom:1px solid var(--line)}}
nav a{{color:var(--text);text-decoration:none;font-size:13px;margin-right:20px}}
nav a:hover{{color:#cfd8c8}}
main{{padding:24px 40px 60px;display:grid;gap:24px;grid-template-columns:repeat(auto-fill,minmax(600px,1fr))}}
.card{{background:var(--panel);border:1px solid var(--line);border-radius:8px;overflow:hidden}}
.card header{{display:flex;justify-content:space-between;align-items:baseline;padding:14px 16px 10px;border-bottom:1px solid var(--line)}}
h2{{margin:0;font-size:17px}}
.tag{{font-size:11.5px;color:var(--muted);border:1px solid #34464d;border-radius:99px;padding:2px 10px}}
img{{display:block;width:100%;height:auto;background:#000}}
.pair{{display:grid;grid-template-columns:1fr 1fr}}
.pair figure{{margin:0;border-right:1px solid var(--line)}} .pair figure:last-child{{border-right:0}}
figcaption{{font-size:11px;color:var(--muted);padding:6px 10px;border-top:1px solid var(--line)}}
.notes{{padding:12px 16px 14px}}
.row{{display:grid;grid-template-columns:52px 1fr;gap:10px;font-size:13.5px;margin:5px 0}}
.row b{{color:var(--muted);font-weight:400}} .meta b{{color:#cfd8c8}}
.wide{{grid-column:1/-1}}
.strip{{display:grid;grid-template-columns:repeat(5,1fr)}}
.strip4{{display:grid;grid-template-columns:repeat(4,1fr)}}
.strip figure,.strip4 figure{{margin:0;border-right:1px solid var(--line)}} .strip figure:last-child,.strip4 figure:last-child{{border-right:0}}
footer{{padding:22px 40px 50px;color:var(--muted);font-size:12.5px;border-top:1px solid var(--line)}}
footer code{{color:#cfd8c8}}
</style></head><body>
<header class="top"><h1>真三维体素图谱</h1>
<div class="lede">这一版是<b>真 3D</b>：Camera3D + 每个节点/链路都是 MultiMesh 立方体，可旋转。
<b>空间堆叠</b>：核心悬在 +0.78 m 高处、四维枢纽在水平面圆周上（半径 0.62 m）、
证据向外上方放射、防御下沉到 −0.46 m。
<b>流光已压低</b>：无高光、无过曝，靠自发光托暗面。</div></header>
<nav><a href="#m3_memory">记忆</a><a href="#m3_defense">防御</a><a href="#m3_impulse">冲动</a><a href="#m3_relation">关系</a>
<a href="#growth">生长</a><a href="#angles">多角度</a></nav>
<main>
{''.join(cards)}
<section class="card wide" id="growth"><header><h2>动态生长</h2><span class="tag">立方体从核里长出来</span></header>
<div class="strip">{growth}</div>
<div class="notes"><div class="row"><b>说明</b><span>帧 0 只有核心，随后节点放大、链路逐段铺出。</span></div></div></section>
<section class="card wide" id="angles"><header><h2>多角度</h2><span class="tag">旋转后画面不同 → 真 3D</span></header>
<div class="strip4">{angles}</div>
<div class="notes"><div class="row"><b>说明</b><span>同一张图绕 Y 轴旋转四个角度，能看出核心悬空、枢纽成环、防御在下。</span></div></div></section>
</main>
<footer>{len(files)} 张 · <code>tools/capture_graph_3d.py</code> · <code>prototype/psyche_graph_3d.gd</code> + <code>psyche_graph_3d_view.gd</code></footer>
</body></html>"""
    HTML.write_text(html, encoding="utf-8")
    print(f"wrote {HTML} ({HTML.stat().st_size} bytes), {len(files)} images")
    (OUT / "manifest.json").write_text(json.dumps(
        {k: {kk: vv for kk, vv in v.items() if kk != "path"} for k, v in files.items()},
        ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())