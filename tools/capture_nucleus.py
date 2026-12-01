"""渲染精神核分形（4 核 × 2 情感 + 5 帧生长），生成单文件 HTML。

产物：
  deliverables/nucleus_fractal/*.png
  deliverables/精神核分形.html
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
OUT = ROOT / "deliverables" / "nucleus_fractal"
HTML = ROOT / "deliverables" / "精神核分形.html"

NUCLEI = [
    ("n_memory", "记忆核", "枝在中途一分二",
     "回忆不走直线：说到一半改道。", "适合「证词/档案」相关视图。"),
    ("n_defense", "防御核", "枝提前停住 + 外围护环",
     "话到边界就停，外面套一圈壳。", "适合「防御机制」主视图。"),
    ("n_impulse", "冲动核", "枝越过边界、末端鼓大",
     "刹不住：越过该停的地方，末端反而更粗。", "适合「愤怒/失控」状态。"),
    ("n_relation", "关系核", "枝穿过核连到对侧",
     "条条线都连着别人，没有单向的关系。", "适合「关系图/协作」视图。"),
]

ORANGE = [("#6e2a0c", "深橙 deep", "底色/辅助结构"),
          ("#e0611c", "中橙 mid", "枝的主色"),
          ("#ff9a4a", "热橙 hot", "核 / 流光 / 高光")]


def png_size(raw: bytes) -> tuple[int, int]:
    pos = 8
    while pos < len(raw):
        ln = struct.unpack(">I", raw[pos:pos + 4])[0]
        if raw[pos + 4:pos + 8] == b"IHDR":
            return struct.unpack(">II", raw[pos + 8:pos + 16])
        pos += 12 + ln
    return 0, 0


def png_stats(raw: bytes) -> dict:
    """粗算可读性：可辨色数、平均亮度、亮部占比。"""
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
    colors, lit, total, s = set(), 0, 0, 0.0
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
                s += v
                total += 1
                if v > 0.30:
                    lit += 1
    return {"colors": len(colors), "mean": s / max(total, 1), "bright": lit / max(total, 1)}


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):
        old.unlink()

    r = subprocess.run(
        [str(GODOT), "--path", str(ROOT / "prototype"), "--resolution", "1600x1000",
         "--script", "res://tests/nucleus_render.gd"],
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
        st = png_stats(raw)
        files[key] = {"path": p, "bytes": len(raw), "w": w, "h": h, **st}
        print(f"saved {key}.png {len(raw)}B {w}x{h} colors={st.get('colors')} mean={st.get('mean'):.3f}")

    if not files:
        print("no images; stderr tail:")
        print((r.stderr or "")[-900:])
        return 1

    def b64(key: str) -> str:
        return base64.b64encode(files[key]["path"].read_bytes()).decode("ascii")

    cards = []
    for key, name, rule, read, use in NUCLEI:
        c, t = f"{key}_calm", f"{key}_tense"
        if c not in files or t not in files:
            continue
        mc = files[c]
        cards.append(f"""
    <section class="card" id="{key}">
      <header><h2>{name}</h2><span class="rule">{rule}</span></header>
      <div class="pair">
        <figure><img src="data:image/png;base64,{b64(c)}" alt="{name} 稳定"><figcaption>稳定 · valence +0.35 / arousal 0.25</figcaption></figure>
        <figure><img src="data:image/png;base64,{b64(t)}" alt="{name} 紧绷"><figcaption>紧绷 · valence −0.55 / arousal 0.90</figcaption></figure>
      </div>
      <div class="notes">
        <div class="row"><b>读法</b><span>{read}</span></div>
        <div class="row"><b>用在哪</b><span>{use}</span></div>
        <div class="row meta"><b>实测</b><span>{mc['colors']} 色 · 平均亮度 {mc['mean']:.2f} · 亮部占比 {mc['bright']*100:.1f}%</span></div>
      </div>
    </section>""")

    growth_imgs = []
    for i in range(5):
        k = f"growth_{i}"
        if k in files:
            growth_imgs.append(
                f'<figure><img src="data:image/png;base64,{b64(k)}" alt="生长 {i}/4">'
                f'<figcaption>{i}/4</figcaption></figure>')
    growth = ""
    if growth_imgs:
        growth = f"""
    <section class="card wide" id="growth">
      <header><h2>动态生长</h2><span class="rule">growth 0 → 1</span></header>
      <div class="strip">{''.join(growth_imgs)}</div>
      <div class="notes"><div class="row"><b>说明</b><span>同一个核，growth 从 0 推到 1：枝从核里长出来，可见"在长"而不是静态图案。</span></div></div>
    </section>"""

    swatches = "".join(
        f'<div class="sw"><span class="chip" style="background:{hexv}"></span>'
        f'<b>{label}</b><code>{hexv}</code><i>{purpose}</i></div>'
        for hexv, label, purpose in ORANGE)

    html = f"""<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>SHIFT · 精神核分形</title>
<style>
:root{{--bg:#04080b;--panel:#0a1418;--line:#22343a;--text:#e1e3d6;--muted:#8fa3a1;--hot:#ff9a4a;--mid:#e0611c;--deep:#6e2a0c;--cool:#a4c6a8}}
*{{box-sizing:border-box}}
body{{margin:0;background:var(--bg);color:var(--text);font-family:"Microsoft YaHei UI","Microsoft YaHei",system-ui,sans-serif;line-height:1.72}}
header.top{{padding:38px 40px 20px;border-bottom:1px solid var(--line)}}
h1{{margin:0 0 10px;font-size:29px;letter-spacing:1px;font-weight:600;color:var(--hot)}}
.lede{{color:var(--muted);font-size:14px;max-width:940px}}
.lede b{{color:var(--text)}}
nav{{position:sticky;top:0;z-index:9;background:#04080bee;backdrop-filter:blur(8px);padding:10px 40px;border-bottom:1px solid var(--line)}}
nav a{{color:var(--text);text-decoration:none;font-size:13px;margin-right:20px;border-bottom:1px solid transparent}}
nav a:hover{{color:var(--hot);border-bottom-color:var(--hot)}}
main{{padding:24px 40px 60px;display:grid;gap:24px;grid-template-columns:repeat(auto-fill,minmax(600px,1fr))}}
.card{{background:var(--panel);border:1px solid var(--line);border-radius:8px;overflow:hidden}}
.card header{{display:flex;align-items:baseline;justify-content:space-between;gap:12px;padding:14px 16px 10px;border-bottom:1px solid var(--line)}}
h2{{margin:0;font-size:17px;font-weight:600}}
.rule{{font-size:11.5px;color:var(--mid);border:1px solid #4a2a14;border-radius:99px;padding:2px 10px;white-space:nowrap}}
.card img{{display:block;width:100%;height:auto;background:#000}}
.pair{{display:grid;grid-template-columns:1fr 1fr}}
.pair figure{{margin:0;border-right:1px solid var(--line)}}
.pair figure:last-child{{border-right:0}}
figcaption{{font-size:11px;color:var(--muted);padding:6px 10px;border-top:1px solid var(--line)}}
.notes{{padding:12px 16px 14px}}
.row{{display:grid;grid-template-columns:52px 1fr;gap:10px;font-size:13.5px;margin:6px 0}}
.row b{{color:var(--muted);font-weight:400}}
.meta b{{color:var(--mid)}}
.wide{{grid-column:1/-1}}
.strip{{display:grid;grid-template-columns:repeat(5,1fr)}}
.strip figure{{margin:0;border-right:1px solid var(--line)}}
.strip figure:last-child{{border-right:0}}
.palette{{padding:14px 16px;display:grid;gap:10px}}
.sw{{display:grid;grid-template-columns:44px 110px 90px 1fr;align-items:center;gap:10px;font-size:13px}}
.chip{{height:26px;border-radius:4px;border:1px solid #ffffff22;display:block}}
.sw code{{font-family:Consolas,monospace;color:var(--muted);font-size:12px}}
.sw i{{color:var(--muted);font-style:normal;font-size:12px}}
footer{{padding:22px 40px 50px;color:var(--muted);font-size:12.5px;border-top:1px solid var(--line)}}
footer code{{color:var(--hot)}}
</style></head><body>
<header class="top">
  <h1>精神核 · 从核生成的分形</h1>
  <div class="lede">
    按你的反馈重做：<b>去掉角色</b>（分形自己成立）、<b>从核生成</b>（四区激活 → 四组粗枝）、
    <b>可见的生与流动</b>（growth 推着长出来，流光沿枝向外跑，速度随唤起）、
    <b>提高可读性</b>（每区只 2 根枝、3 级明度带、无满屏噪声）、
    <b>重做橘色</b>（三段明确色阶，不再是发灰的沙色）。
  </div>
</header>
<nav>
  <a href="#n_memory">记忆核</a><a href="#n_defense">防御核</a>
  <a href="#n_impulse">冲动核</a><a href="#n_relation">关系核</a>
  <a href="#growth">动态生长</a><a href="#palette">橘色色阶</a>
</nav>
<main>
{''.join(cards)}
{growth}
<section class="card wide" id="palette">
  <header><h2>橘色色阶</h2><span class="rule">三段，不是一档</span></header>
  <div class="palette">{swatches}</div>
  <div class="notes"><div class="row"><b>为什么</b><span>之前用的 #d9b983 是低饱和沙色，在深底上只像"旧金"而不像橘，且和米色文字撞色。
  现在拆成深/中/热三段：深橙只做底与辅助结构，中橙做枝的主体，热橙只给核与流光——层级清楚，才认得出来。</span></div></div>
</section>
</main>
<footer>
  {len(files)} 张 · 生成脚本 <code>tools/capture_nucleus.py</code> · shader <code>prototype/shaders/psyche_nucleus.gdshader</code>
</footer>
</body></html>"""
    HTML.write_text(html, encoding="utf-8")
    print(f"wrote {HTML} ({HTML.stat().st_size} bytes), {len(files)} images")
    (OUT / "manifest.json").write_text(json.dumps(
        {k: {kk: vv for kk, vv in v.items() if kk != "path"} for k, v in files.items()},
        ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())