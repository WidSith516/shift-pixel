"""渲染根系图谱并生成单文件 HTML。"""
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
OUT = ROOT / "deliverables" / "root_graph"
HTML = ROOT / "deliverables" / "根系图谱.html"
LOG = ROOT / "deliverables" / "rgr.out.log"

SCEN = [
    ("w_default", "默认权重", "decision_weights_v2.json 的出厂值", "防御 0.50 / 疾病 0.18 / 需求 0.14 / 边界 0.10 / 关系 0.04 / 制度 0.04"),
    ("w_defence_heavy", "防御主导", "防御机制被激活且是主因", "防御 0.78 —— 主根明显最粗最深"),
    ("w_need_heavy", "需求主导", "疲劳/未满足压过防御", "需求 0.56 —— 需求这条主根变粗"),
    ("w_relation_heavy", "关系主导", "团结/自利主导", "关系 0.52 —— 关系主根与横向连接同时变粗"),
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
    lit = tot = warm = cool = 0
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
                if v > 0.045:
                    lit += 1
                    if r > bl * 1.10:
                        warm += 1
                    elif bl > r * 1.06:
                        cool += 1
    return {"lit": round(lit / max(tot, 1) * 100, 1),
            "warm": round(warm / max(lit, 1) * 100, 0),
            "cool": round(cool / max(lit, 1) * 100, 0)}


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):
        old.unlink()

    if not LOG.exists():
        print("render log missing; running renderer")
        r = subprocess.run([str(GODOT), "--path", str(ROOT / "prototype"),
                            "--resolution", "1600x1000",
                            "--script", "res://tests/root_graph_render.gd"],
                           capture_output=True, text=True, encoding="utf-8",
                           errors="replace", timeout=600)
        LOG.write_text((r.stdout or "") + "\n" + (r.stderr or ""), encoding="utf-8")

    text = LOG.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
    files: dict[str, dict] = {}
    for m in re.finditer(r"PAYLOAD ([A-Za-z0-9_]+) ([A-Za-z0-9+/=]+)", text):
        key, b64 = m.group(1), m.group(2)
        try:
            raw = base64.b64decode(b64)
        except Exception:
            continue
        p = OUT / f"{key}.png"
        p.write_bytes(raw)
        files[key] = {"path": p, "bytes": len(raw), **png_stats(raw)}
        print(f"saved {key}.png {len(raw)}B lit={files[key]['lit']}%")

    if not files:
        print("no images")
        return 1

    def b64(k):
        return base64.b64encode(files[k]["path"].read_bytes()).decode("ascii")

    cards = []
    for key, name, why, detail in SCEN:
        if key not in files:
            continue
        f = files[key]
        cards.append(f"""
    <section class="card" id="{key}">
      <header><h2>{name}</h2><span class="tag">{f['lit']}% 亮部</span></header>
      <img src="data:image/png;base64,{b64(key)}" alt="{name}">
      <div class="notes">
        <div class="row"><b>何时</b><span>{why}</span></div>
        <div class="row"><b>权重</b><span class="mono">{detail}</span></div>
        <div class="row meta"><b>冷暖</b><span>暖 {f['warm']}% · 冷 {f['cool']}%</span></div>
      </div>
    </section>""")

    picked = ('<figure><img src="data:image/png;base64,%s"><figcaption>点击根冠后高亮</figcaption></figure>' % b64("picked_crown")) if "picked_crown" in files else ""
    growth = "".join(
        f'<figure><img src="data:image/png;base64,{b64(f"growth_{i}")}"><figcaption>{i}/4</figcaption></figure>'
        for i in range(5) if f"growth_{i}" in files)
    yaws = "".join(
        f'<figure><img src="data:image/png;base64,{b64(k)}"><figcaption>{n}</figcaption></figure>'
        for k, n in [("yaw_0", "0°"), ("yaw_12", "+7°"), ("yaw_26", "+15°（上限）"), ("yaw_-26", "−15°（上限）")]
        if k in files)

    html = f"""<!doctype html><html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>SHIFT · 根系图谱</title>
<style>
:root{{--bg:#04080a;--panel:#0a1418;--line:#20323a;--text:#e1e3d6;--muted:#8fa3a1;--warm:#d8b47a;--cool:#7fa8b8}}
*{{box-sizing:border-box}}
body{{margin:0;background:var(--bg);color:var(--text);font-family:"Microsoft YaHei UI",system-ui,sans-serif;line-height:1.7}}
header.top{{padding:36px 40px 18px;border-bottom:1px solid var(--line)}}
h1{{margin:0 0 10px;font-size:28px;color:#dfe4d2;letter-spacing:1px}}
.lede{{color:var(--muted);font-size:14px;max-width:1000px}}
.lede b{{color:var(--text)}}
nav{{position:sticky;top:0;background:#04080aee;backdrop-filter:blur(8px);padding:10px 40px;border-bottom:1px solid var(--line)}}
nav a{{color:var(--text);text-decoration:none;font-size:13px;margin-right:20px}}
nav a:hover{{color:var(--warm)}}
main{{padding:24px 40px 60px;display:grid;gap:24px;grid-template-columns:repeat(auto-fill,minmax(620px,1fr))}}
.card{{background:var(--panel);border:1px solid var(--line);border-radius:8px;overflow:hidden}}
.card header{{display:flex;justify-content:space-between;align-items:baseline;padding:14px 16px 10px;border-bottom:1px solid var(--line)}}
h2{{margin:0;font-size:17px}}
.tag{{font-size:11.5px;color:var(--cool);border:1px solid #2f444a;border-radius:99px;padding:2px 10px}}
img{{display:block;width:100%;height:auto;background:#000}}
.notes{{padding:12px 16px 14px}}
.row{{display:grid;grid-template-columns:52px 1fr;gap:10px;font-size:13.5px;margin:5px 0}}
.row b{{color:var(--muted);font-weight:400}}
.mono{{font-family:Consolas,monospace;font-size:12.5px;color:#b9c8b8}}
.meta b{{color:var(--warm)}}
.wide{{grid-column:1/-1}}
.strip{{display:grid;grid-template-columns:repeat(5,1fr)}}
.strip4{{display:grid;grid-template-columns:repeat(4,1fr)}}
.strip figure,.strip4 figure{{margin:0;border-right:1px solid var(--line)}} .strip figure:last-child,.strip4 figure:last-child{{border-right:0}}
figcaption{{font-size:11px;color:var(--muted);padding:6px 10px;border-top:1px solid var(--line)}}
footer{{padding:22px 40px 50px;color:var(--muted);font-size:12.5px;border-top:1px solid var(--line)}}
footer code{{color:#dfe4d2}}
</style></head><body>
<header class="top">
  <h1>根系图谱 · 六因素决策可视化</h1>
  <div class="lede">
    形态改成<b>向下生长的根系</b>：根冠在最上，六条主根向下分叉，越深越细，证据像根毛挂在末梢，防御是深处的硬结。
    <b>主根粗细 = decision_layer 的实际权重</b>——所以"什么影响了 NPC 判断"在图上一眼可数，不用读表。
    光照改成<b>暖主光 + 冷补光 + 底部反弹光</b>，材质按高度做冷暖渐变（越深越冷），不再是一套平材质。
    相机<b>固定 3/4 俯视</b>，只允许 ±15° 偏航与小幅推拉。
  </div>
</header>
<nav><a href="#w_default">默认</a><a href="#w_defence_heavy">防御主导</a><a href="#w_need_heavy">需求主导</a><a href="#w_relation_heavy">关系主导</a>
<a href="#growth">生长</a><a href="#yaws">视角</a></nav>
<main>
{''.join(cards)}
<section class="card wide" id="growth"><header><h2>生长序列</h2><span class="tag">根从根冠往下扎</span></header>
<div class="strip">{growth}</div>
<div class="notes"><div class="row"><b>说明</b><span>帧 0 只有根冠，逐帧主根延伸、侧根长出、根毛出现。</span></div></div></section>
<section class="card wide" id="yaws"><header><h2>固定视角 · 小幅可调</h2><span class="tag">±15° 上限</span></header>
<div class="strip4">{yaws}</div>
<div class="notes"><div class="row"><b>说明</b><span>基准是 3/4 俯视；用户最多左右转 15°，超出被夹住（探针已验证 <code>yaw_clamped</code>）。</span></div></div></section>
</main>
<footer>{len(files)} 张 · <code>tools/capture_root_graph.py</code> · <code>prototype/psyche_root_layout.gd</code> / <code>psyche_root_view.gd</code></footer>
</body></html>"""
    HTML.write_text(html, encoding="utf-8")
    print(f"wrote {HTML} ({HTML.stat().st_size} bytes), {len(files)} images")
    return 0


if __name__ == "__main__":
    sys.exit(main())