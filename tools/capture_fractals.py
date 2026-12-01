"""渲染 6 种分形候选（× 2 状态 + 2 张体素合成），并生成单文件 HTML 画廊。

用法：python tools/capture_fractals.py
产物：
  deliverables/fractal_candidates/*.png
  deliverables/分形候选.html   （自包含，图片内嵌 base64）
"""
from __future__ import annotations

import base64
import hashlib
import json
import pathlib
import re
import struct
import subprocess
import sys
import zlib

ROOT = pathlib.Path(r"D:\shift-pixel")
GODOT = pathlib.Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
OUT = ROOT / "deliverables" / "fractal_candidates"
HTML = ROOT / "deliverables" / "分形候选.html"

META = [
    {
        "id": "a_dendrite", "name": "A · 枝丝", "en": "Dendrite",
        "idea": "IFS 折叠出的细丝，整格量化成体素，格内假挤出（左上亮、右下暗）。",
        "read": "越深的枝越细越暗；暖金点是证词落点。",
        "use": "默认推荐。和现有角色体素同一套网格语言，最不容易出错。",
        "cost": "16 次 IFS，最便宜",
        "risk": "拓扑比较「生物」，久看容易联想到珊瑚/血管，可能偏软。",
    },
    {
        "id": "b_lattice", "name": "B · 晶格", "en": "Lattice",
        "idea": "两组平面波干涉，按高度量化成 6–11 级台阶，每级一个体素层。",
        "read": "亮阶＝说出口的部分；暗阶＝压着的；遮挡越高，最高的几阶被截断。",
        "use": "适合当「房间剖面」，和灰盒的双层结构同构。",
        "cost": "2 次 sin + 1 次噪声，便宜",
        "risk": "静态看像地形图，情绪浓度低；需要靠节点灯补人味。",
    },
    {
        "id": "c_circuit", "name": "C · 走线", "en": "Circuit",
        "idea": "网格上每格按 hash 决定横/竖/交叉，脉冲沿路径流动，断口＝说不下去的地方。",
        "read": "亮脉冲＝此刻被说出的事；断口越多，遮挡越重。",
        "use": "最「制度感」的一个，适合当事件页背景。",
        "cost": "纯 hash，最便宜",
        "risk": "直角太多会像科技 UI，和 90 年代工业感有轻微冲突。",
    },
    {
        "id": "d_strata", "name": "D · 地层", "en": "Strata",
        "idea": "每列一个沉积高度，切 5–9 条色带；侵蚀噪声咬出缺口，露出更深层。",
        "read": "水平带＝不同时期的说法；裂口＝记不清或被抹掉的部分。",
        "use": "最安静的一个，适合长时间盯；也最贴「档案」主题。",
        "cost": "4 阶 fbm，中等",
        "risk": "对比度低，缩略图里容易糊成一片。",
    },
    {
        "id": "e_mycelium", "name": "E · 菌丝", "en": "Mycelium",
        "idea": "三频 fbm 相乘取等值线，阈值化后连通体变实体；碎片化越高切得越碎。",
        "read": "连成一片＝认同的自我叙事；孤立碎点＝不肯承认的部分。",
        "use": "最有「心理」气质，适合精神分析主视图。",
        "cost": "3 组 fbm，最贵",
        "risk": "噪声味重，容易像通用 organic 背景；需要强调节点密度。",
    },
    {
        "id": "f_mirror_hall", "name": "F · 镜厅", "en": "Mirror Hall",
        "idea": "6 层递归门框，每层缩放偏移；门框上每格一盏体素灯，缺口＝不愿再往里走。",
        "read": "套叠层次＝同一件事的不同版本；缺口＝回避。",
        "use": "最「空间」，和 3D 灰盒语言最接近；适合当场景页叠加层。",
        "cost": "6 层循环，便宜",
        "risk": "同心方框容易显得装饰性太强，需要一个非对称的破口。",
    },
]


def png_size(raw: bytes) -> tuple[int, int]:
    w = h = 0
    pos = 8
    while pos < len(raw):
        ln = struct.unpack(">I", raw[pos:pos + 4])[0]
        typ = raw[pos + 4:pos + 8]
        if typ == b"IHDR":
            w, h = struct.unpack(">II", raw[pos + 8:pos + 16])
            break
        pos += 12 + ln
    return w, h


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):
        old.unlink()

    r = subprocess.run(
        [str(GODOT), "--path", str(ROOT / "prototype"), "--resolution", "1600x1000",
         "--script", "res://tests/fractal_candidates_render.gd"],
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=420,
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
        files[key] = {"path": p, "bytes": len(raw), "w": w, "h": h,
                      "sha": hashlib.sha256(raw).hexdigest()[:12]}
        print(f"saved {key}.png {len(raw)}B {w}x{h}")

    if not files:
        print("no images rendered; stderr tail:")
        print((r.stderr or "")[-800:])
        return 1

    # 生成 HTML
    def b64(key: str) -> str:
        return base64.b64encode(files[key]["path"].read_bytes()).decode("ascii")

    cards = []
    for m in META:
        calm = f"{m['id']}_calm"
        tense = f"{m['id']}_tense"
        if calm not in files:
            continue
        pair = ""
        if tense in files:
            pair = f"""
      <div class="pair">
        <figure><img src="data:image/png;base64,{b64(calm)}" alt="{m['name']} 平静"><figcaption>平静 · frag .18 / occl .10</figcaption></figure>
        <figure><img src="data:image/png;base64,{b64(tense)}" alt="{m['name']} 紧绷"><figcaption>紧绷 · frag .82 / occl .62</figcaption></figure>
      </div>"""
        else:
            pair = f'<img src="data:image/png;base64,{b64(calm)}" alt="{m["name"]}">'

        cards.append(f"""
    <section class="card" id="{m['id']}">
      <header>
        <h2>{m['name']} <span class="en">{m['en']}</span></h2>
        <span class="cost">{m['cost']}</span>
      </header>
      {pair}
      <div class="notes">
        <div class="row"><b>做法</b><span>{m['idea']}</span></div>
        <div class="row"><b>读法</b><span>{m['read']}</span></div>
        <div class="row"><b>用在哪</b><span>{m['use']}</span></div>
        <div class="row risk"><b>风险</b><span>{m['risk']}</span></div>
      </div>
      <div class="file">shaders/fractal_styles/{m['id']}.gdshader · {files[calm]['bytes']//1024} KB · {files[calm]['w']}×{files[calm]['h']}</div>
    </section>""")

    combos = []
    for key, label, note in [
        ("a_dendrite_voxel", "A × 体素人像", "枝丝场做背景，体素角色站在右侧。这一张是「分形与体素结合」的实际效果。"),
        ("f_mirror_hall_voxel", "F × 体素人像", "镜厅门框做背景，人站在框内偏右——门中门＋一个人的读法。"),
    ]:
        if key not in files:
            continue
        combos.append(f"""
    <section class="card combo" id="{key}">
      <header><h2>{label}</h2><span class="cost">合成</span></header>
      <img src="data:image/png;base64,{b64(key)}" alt="{label}">
      <div class="notes"><div class="row"><b>说明</b><span>{note}</span></div></div>
    </section>""")

    html = f"""<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>SHIFT · 分形候选</title>
<style>
:root{{--bg:#070d11;--panel:#0e1a20;--line:#27393f;--text:#e1e3d6;--muted:#93a8a6;--accent:#a4c6a8;--amber:#d9b983;--warn:#d39b8d}}
*{{box-sizing:border-box}}
body{{margin:0;background:var(--bg);color:var(--text);font-family:"Microsoft YaHei UI","Microsoft YaHei",system-ui,sans-serif;line-height:1.72}}
header.top{{padding:40px 40px 22px;border-bottom:1px solid var(--line)}}
h1{{margin:0 0 8px;font-size:30px;letter-spacing:1px;color:var(--accent);font-weight:600}}
.lede{{color:var(--muted);font-size:14px;max-width:900px}}
.lede b{{color:var(--text)}}
nav{{position:sticky;top:0;z-index:9;background:#070d11ee;backdrop-filter:blur(8px);padding:10px 40px;border-bottom:1px solid var(--line)}}
nav a{{color:var(--text);text-decoration:none;font-size:13px;margin-right:18px;border-bottom:1px solid transparent}}
nav a:hover{{color:var(--amber);border-bottom-color:var(--amber)}}
main{{padding:26px 40px 60px;display:grid;gap:26px;grid-template-columns:repeat(auto-fill,minmax(560px,1fr))}}
.card{{background:var(--panel);border:1px solid var(--line);border-radius:8px;overflow:hidden;display:flex;flex-direction:column}}
.card header{{display:flex;align-items:baseline;justify-content:space-between;padding:14px 16px 10px;border-bottom:1px solid var(--line)}}
h2{{margin:0;font-size:17px;font-weight:600;color:var(--text)}}
.en{{color:var(--muted);font-size:12px;font-weight:400;margin-left:6px}}
.cost{{font-size:11.5px;color:var(--amber);border:1px solid #3a4a3f;border-radius:99px;padding:2px 9px}}
.card img{{display:block;width:100%;height:auto;background:#000}}
.pair{{display:grid;grid-template-columns:1fr 1fr}}
.pair figure{{margin:0;border-right:1px solid var(--line)}}
.pair figure:last-child{{border-right:0}}
figcaption{{font-size:11px;color:var(--muted);padding:6px 10px;border-top:1px solid var(--line)}}
.notes{{padding:12px 16px 6px}}
.row{{display:grid;grid-template-columns:56px 1fr;gap:10px;font-size:13.5px;margin:6px 0}}
.row b{{color:var(--muted);font-weight:400}}
.risk b{{color:var(--warn)}}
.file{{padding:8px 16px 14px;font-size:11px;color:#63787a;font-family:Consolas,monospace}}
.combo{{grid-column:1/-1}}
footer{{padding:22px 40px 50px;color:var(--muted);font-size:12.5px;border-top:1px solid var(--line)}}
footer code{{color:var(--accent)}}
</style></head><body>
<header class="top">
  <h1>分形候选 · 六种样式与体素结合</h1>
  <div class="lede">
    全部是<b>同一套 data-driven uniform</b>（frag / occl / energy / nodes / seed），
    只换空间规则。每张都做了<b>体素量化</b>：整格取一个平色，再加格内假挤出（左上亮、右下暗），
    所以图形天然是"一格格"的，和角色体素同一套网格语言。
    <br>左边＝平静（frag .18 / occl .10），右边＝紧绷（frag .82 / occl .62）。<b>请按你的审美挑一到两个</b>，我把它接到精神分析页并做成正式版。
  </div>
</header>
<nav>
  <a href="#a_dendrite">A 枝丝</a><a href="#b_lattice">B 晶格</a><a href="#c_circuit">C 走线</a>
  <a href="#d_strata">D 地层</a><a href="#e_mycelium">E 菌丝</a><a href="#f_mirror_hall">F 镜厅</a>
  <a href="#a_dendrite_voxel">体素合成</a>
</nav>
<main>
{''.join(cards)}
{''.join(combos)}
</main>
<footer>
  共 {len(files)} 张 · 尺寸 {files[next(iter(files))]['w']}×{files[next(iter(files))]['h']} ·
  生成脚本 <code>tools/capture_fractals.py</code> ·
  shader 目录 <code>prototype/shaders/fractal_styles/</code>
</footer>
</body></html>"""

    HTML.write_text(html, encoding="utf-8")
    print(f"wrote {HTML} ({HTML.stat().st_size} bytes), {len(files)} images")
    (OUT / "manifest.json").write_text(json.dumps(
        {"generated_by": "tools/capture_fractals.py",
         "files": {k: {"bytes": v["bytes"], "w": v["w"], "h": v["h"], "sha": v["sha"]} for k, v in files.items()}},
        ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())