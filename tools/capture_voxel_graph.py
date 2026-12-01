"""渲染体素图谱（4 维度 × 2 状态 + 生长 + 层叠）并生成单文件 HTML。

产物：
  deliverables/voxel_graph/*.png
  deliverables/体素图谱.html
"""
from __future__ import annotations

import base64
import json
import pathlib
import struct
import subprocess
import sys
import zlib

ROOT = pathlib.Path(r"D:\shift-pixel")
GODOT = pathlib.Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
OUT = ROOT / "deliverables" / "voxel_graph"
HTML = ROOT / "deliverables" / "体素图谱.html"
PALETTE = ROOT / "prototype" / "data" / "reference_palette.json"

DIMS = [
    ("d_memory", "记忆主导", "暖褐 · 回忆不走直线", "记忆区激活最高时，链路由暖褐支脉主导"),
    ("d_defense", "防御主导", "青蓝 · 话到边界就停", "防御区最高时，青蓝短链在外侧围成壳"),
    ("d_impulse", "冲动主导", "玫红 · 刹不住的越界", "冲动区最高时，玫红链穿过边界"),
    ("d_relation", "关系主导", "苔绿 · 条条线连着别人", "关系区最高时，苔绿链横跨全图"),
]


def png_size(raw: bytes):
    pos = 8
    while pos < len(raw):
        ln = struct.unpack(">I", raw[pos:pos + 4])[0]
        if raw[pos + 4:pos + 8] == b"IHDR":
            return struct.unpack(">II", raw[pos + 8:pos + 16])
        pos += 12 + ln
    return 0, 0


def png_stats(raw: bytes) -> dict:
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
    try:
        data = zlib.decompress(idat)
    except Exception:
        return {}
    bpp = 4 if ct == 6 else 3
    stride = w * bpp
    prev = bytearray(stride)
    colors, lit, total = set(), 0, 0
    hues = set()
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
                colors.add((r >> 3, g >> 3, bl >> 3))
                v = (0.2126 * r + 0.7152 * g + 0.0722 * bl) / 255.0
                total += 1
                if v > 0.06:
                    lit += 1
                if v > 0.10:
                    mx, mn = max(r, g, bl), min(r, g, bl)
                    if mx > 0 and (mx - mn) / mx > 0.22:
                        hues.add(int((r * 3 + g * 5 + bl * 2) % 12))
    return {"colors": len(colors), "lit": round(lit / max(total, 1), 3), "hue_bins": len(hues)}


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):
        old.unlink()

    r = subprocess.run(
        [str(GODOT), "--path", str(ROOT / "prototype"), "--resolution", "1600x1000",
         "--script", "res://tests/voxel_graph_render.gd"],
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=480,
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
        w, h = png_size(raw)
        st = png_stats(raw)
        files[key] = {"path": p, "bytes": len(raw), "w": w, "h": h, **st}
        print(f"saved {key}.png {len(raw)}B {w}x{h} colors={st.get('colors')} lit={st.get('lit')}")

    if not files:
        print("no images; stderr tail:")
        print((r.stderr or "")[-900:])
        return 1

    def b64(k: str) -> str:
        return base64.b64encode(files[k]["path"].read_bytes()).decode("ascii")

    palette = json.loads(PALETTE.read_text(encoding="utf-8"))
    dims_meta = palette.get("dimensions", {})
    swatches = ""
    for key, label in [("memory", "记忆"), ("defense", "防御"), ("impulse", "冲动"), ("relation", "关系")]:
        if key not in dims_meta:
            continue
        fam = dims_meta[key].get("hue_family", {})
        swatches += (f'<div class="sw"><span class="chip" style="background:{fam.get("hex","#666")}"></span>'
                     f'<b>{label}</b><code>{fam.get("hex","")}</code>'
                     f'<i>h {fam.get("hue",0):.0f}° · s {fam.get("s",0):.2f}</i></div>')

    cards = []
    for key, name, read, use in DIMS:
        c, t = f"{key}_calm", f"{key}_tense"
        if c not in files or t not in files:
            continue
        st = files[c]
        cards.append(f"""
    <section class="card" id="{key}">
      <header><h2>{name}</h2><span class="rule">{read}</span></header>
      <div class="pair">
        <figure><img src="data:image/png;base64,{b64(c)}" alt="{name} 稳定"><figcaption>稳定 · 该区最强</figcaption></figure>
        <figure><img src="data:image/png;base64,{b64(t)}" alt="{name} 紧绷"><figcaption>紧绷 · 其余区压到 50%</figcaption></figure>
      </div>
      <div class="notes">
        <div class="row"><b>读法</b><span>{use}</span></div>
        <div class="row meta"><b>实测</b><span>{st['colors']} 色 · 亮部 {st['lit']*100:.1f}% · 色相桶 {st['hue_bins']}</span></div>
      </div>
    </section>""")

    growth = "".join(
        f'<figure><img src="data:image/png;base64,{b64(f"growth_{i}")}" alt="生长 {i}/4"><figcaption>{i}/4</figcaption></figure>'
        for i in range(5) if f"growth_{i}" in files)
    layers = "".join(
        f'<figure><img src="data:image/png;base64,{b64(f"layer_{v}")}" alt="层叠 {v}"><figcaption>depth_mix {v}</figcaption></figure>'
        for v in (0, 55, 100) if f"layer_{v}" in files)

    html = f"""<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>SHIFT · 体素图谱</title>
<style>
:root{{--bg:#04070a;--panel:#0a1418;--line:#20323a;--text:#e1e3d6;--muted:#8fa3a1;
--memory:#886843;--defense:#437688;--impulse:#8f466b;--relation:#44813f}}
*{{box-sizing:border-box}}
body{{margin:0;background:var(--bg);color:var(--text);font-family:"Microsoft YaHei UI","Microsoft YaHei",system-ui,sans-serif;line-height:1.72}}
header.top{{padding:38px 40px 20px;border-bottom:1px solid var(--line)}}
h1{{margin:0 0 10px;font-size:28px;letter-spacing:1px;font-weight:600;color:#cfd8c8}}
.lede{{color:var(--muted);font-size:14px;max-width:960px}}
.lede b{{color:var(--text)}}
nav{{position:sticky;top:0;z-index:9;background:#04070aee;backdrop-filter:blur(8px);padding:10px 40px;border-bottom:1px solid var(--line)}}
nav a{{color:var(--text);text-decoration:none;font-size:13px;margin-right:20px;border-bottom:1px solid transparent}}
nav a:hover{{color:#cfd8c8;border-bottom-color:#cfd8c8}}
main{{padding:24px 40px 60px;display:grid;gap:24px;grid-template-columns:repeat(auto-fill,minmax(600px,1fr))}}
.card{{background:var(--panel);border:1px solid var(--line);border-radius:8px;overflow:hidden}}
.card header{{display:flex;align-items:baseline;justify-content:space-between;gap:12px;padding:14px 16px 10px;border-bottom:1px solid var(--line)}}
h2{{margin:0;font-size:17px;font-weight:600}}
.rule{{font-size:11.5px;color:var(--muted)}}
img{{display:block;width:100%;height:auto;background:#000;image-rendering:pixelated}}
.pair{{display:grid;grid-template-columns:1fr 1fr}}
.pair figure{{margin:0;border-right:1px solid var(--line)}}
.pair figure:last-child{{border-right:0}}
figcaption{{font-size:11px;color:var(--muted);padding:6px 10px;border-top:1px solid var(--line)}}
.notes{{padding:12px 16px 14px}}
.row{{display:grid;grid-template-columns:52px 1fr;gap:10px;font-size:13.5px;margin:6px 0}}
.row b{{color:var(--muted);font-weight:400}}
.meta b{{color:#cfd8c8}}
.wide{{grid-column:1/-1}}
.strip{{display:grid;grid-template-columns:repeat(5,1fr)}}
.strip3{{display:grid;grid-template-columns:repeat(3,1fr)}}
.strip figure,.strip3 figure{{margin:0;border-right:1px solid var(--line)}}
.strip figure:last-child,.strip3 figure:last-child{{border-right:0}}
.palette{{padding:14px 16px;display:grid;gap:10px}}
.sw{{display:grid;grid-template-columns:44px 90px 90px 1fr;align-items:center;gap:10px;font-size:13px}}
.chip{{height:26px;border-radius:4px;border:1px solid #ffffff22;display:block}}
.sw code{{font-family:Consolas,monospace;color:var(--muted);font-size:12px}}
.sw i{{color:var(--muted);font-style:normal;font-size:12px}}
footer{{padding:22px 40px 50px;color:var(--muted);font-size:12.5px;border-top:1px solid var(--line)}}
footer code{{color:#cfd8c8}}
</style></head><body>
<header class="top">
  <h1>体素图谱 · 链路 · 三层叠加</h1>
  <div class="lede">
    按你的三条反馈重做：<b>真体素</b>（每格平色 + 格内三面挤出 + 格缝，实测格内变异 0.15 / 跨格 2.05）、
    <b>区分色相</b>（四维度各占一色相族，最小间距 60°，色值来自参考图提取的"色彩气质"）、
    <b>叠加与链路</b>（三层深度叠加 + 6 节点 7 条曼哈顿走线，链路本身就是体素格）。
    <br>三个"参考图维度"分别落地：图像/关系信息架构 → 节点连线层级；色彩气质 → 四色相族；空间构图 → 三层叠加。
  </div>
</header>
<nav>
  <a href="#d_memory">记忆</a><a href="#d_defense">防御</a><a href="#d_impulse">冲动</a><a href="#d_relation">关系</a>
  <a href="#growth">生长</a><a href="#layers">层叠</a><a href="#palette">维度色</a>
</nav>
<main>
{''.join(cards)}
<section class="card wide" id="growth">
  <header><h2>动态生长</h2><span class="rule">growth 0 → 1（节点先亮、链路随后延伸）</span></header>
  <div class="strip">{growth}</div>
  <div class="notes"><div class="row"><b>说明</b><span>帧 0 只有零星节点，帧 4 链路连成图。不是淡入，是逐段"建起来"。</span></div></div>
</section>
<section class="card wide" id="layers">
  <header><h2>三层叠加</h2><span class="rule">depth_mix 0 / 0.55 / 1.0</span></header>
  <div class="strip3">{layers}</div>
  <div class="notes"><div class="row"><b>说明</b><span>远层格大而暗、近层格小而亮，三层相加。depth_mix 控制叠加强度，0 时只剩单层。</span></div></div>
</section>
<section class="card wide" id="palette">
  <header><h2>四维度色相族</h2><span class="rule">从参考图色彩维度提取 · 最小间距 60°</span></header>
  <div class="palette">{swatches}</div>
  <div class="notes"><div class="row"><b>来源</b><span>参考图整体偏暗、低饱和（平均 s≈0.13 / l≈0.34）。
  维度色沿用这个气质，只把色相按 90° 铺开，保证四区一眼可分——这是"提取维度"而不是"复制原图"。</span></div></div>
</section>
</main>
<footer>{len(files)} 张 · <code>tools/capture_voxel_graph.py</code> · shader <code>prototype/shaders/psyche_voxel_graph.gdshader</code></footer>
</body></html>"""
    HTML.write_text(html, encoding="utf-8")
    print(f"wrote {HTML} ({HTML.stat().st_size} bytes), {len(files)} images")
    (OUT / "manifest.json").write_text(json.dumps(
        {k: {kk: vv for kk, vv in v.items() if kk != "path"} for k, v in files.items()},
        ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())