"""解码 strata_render 的 PAYLOAD，生成《分层图谱》评审页（单文件 HTML）。"""
from __future__ import annotations

import base64
import pathlib
import re
import struct
import subprocess
import sys
import zlib

ROOT = pathlib.Path(r"D:\shift-pixel")
GODOT = pathlib.Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
OUT = ROOT / "deliverables" / "strata"
HTML = ROOT / "deliverables" / "分层图谱.html"
LOG = ROOT / "deliverables" / "strata.out.log"

RESIDENTS = [
    ("r_hypervigilance", "过度警觉 · 选择休息",
     "scanning/checking 被条件易感表点亮（蓝=惧族色相）；其余 26 个防御退回中性灰。"
     "警觉外扩：防御环半径被 vigilance 推大；红边压向惧簇、绿缓解边流向静簇。"),
    ("r_social_withdrawal", "社交回避 · 照常上岗",
     "avoidance 点亮（红边压向惧簇）。退缩内收：withdrawal 把防御环半径拉小；"
     "稳定态下顶部「支撑」最亮。"),
    ("r_collapsed", "解离 · 防御失效",
     "numbing/distancing/somatizing 齐亮（木族蓝灰→点亮处显色）；失禁接管顶部；"
     "愤怒 70 + 低健康 → 湍流高，分形枝桠张角明显比其他人野。"),
    ("r_helplessness", "习得性无助 · 不再提问",
     "passive_aggression/numbing 中等激活（怒族红、木族蓝灰各就其位）；"
     "疲劳 75 → 链步长变粗疏，整张图的纹理与前三人不同。"),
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
    lit = tot = glow = green = red = 0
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
                    if v > 0.30:
                        glow += 1
                    if g > r * 1.25 and g > bl * 1.1:
                        green += 1
                    if r > g * 1.5 and r > bl * 1.3:
                        red += 1
    return {"lit": round(lit / max(tot, 1) * 100, 1),
            "glow": round(glow / max(tot, 1) * 100, 1),
            "green": round(green / max(lit, 1) * 100, 1),
            "red": round(red / max(lit, 1) * 100, 1)}


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):
        old.unlink()

    if not LOG.exists():
        print("render log missing; running renderer")
        r = subprocess.run([str(GODOT), "--path", str(ROOT / "prototype"),
                            "--script", "res://tests/strata_render.gd"],
                           capture_output=True, text=True, encoding="utf-8",
                           errors="replace", timeout=600)
        LOG.write_text((r.stdout or "") + "\n" + (r.stderr or ""), encoding="utf-8")

    text = LOG.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
    files: dict[str, dict] = {}
    for m in re.finditer(r"PAYLOAD ([A-Za-z0-9_\-]+) ([A-Za-z0-9+/=]+)", text):
        key, b64 = m.group(1), m.group(2)
        try:
            raw = base64.b64decode(b64)
        except Exception:
            continue
        p = OUT / f"{key}.png"
        p.write_bytes(raw)
        files[key] = {"path": p, "bytes": len(raw), **png_stats(raw)}
        print(f"saved {key}.png {len(raw)}B lit={files[key].get('lit')}% "
              f"glow={files[key].get('glow')}% green={files[key].get('green')}% red={files[key].get('red')}%")

    if not files:
        print("no images")
        return 1

    def b64(k):
        return base64.b64encode(files[k]["path"].read_bytes()).decode("ascii")

    cards = []
    for key, name, why in RESIDENTS:
        if key not in files:
            continue
        f = files[key]
        cards.append(f"""
    <section class="card" id="{key}">
      <header><h2>{name}</h2><span class="tag">亮 {f['lit']}% · 辉光 {f['glow']}%</span></header>
      <img src="data:image/png;base64,{b64(key)}" alt="{name}">
      <div class="notes">
        <div class="row"><b>看点</b><span>{why}</span></div>
        <div class="row meta"><b>符号色</b><span>绿(共激活/缓解) {f['green']}% · 红(冲突/压制) {f['red']}%</span></div>
      </div>
    </section>""")

    growth = "".join(
        f'<figure><img src="data:image/png;base64,{b64(f"growth_{i}")}"><figcaption>生长 {i}/4</figcaption></figure>'
        for i in range(5) if f"growth_{i}" in files)
    yaws = "".join(
        f'<figure><img src="data:image/png;base64,{b64(k)}"><figcaption>{n}</figcaption></figure>'
        for k, n in [("yaw_0", "基准"), ("yaw_35", "+20°"), ("yaw_-35", "−20°")]
        if k in files)
    picked = (f'<section class="card wide"><header><h2>点击反馈</h2><span class="tag">scanning 高亮</span></header>'
              f'<img src="data:image/png;base64,{b64("picked_scanning")}">'
              f'<div class="notes"><div class="row"><b>说明</b><span>点击防御节点：节点提亮 + 面板下方给出该防御的可观察行为与代价（只有行为文字，没有任何数字）。</span></div></div></section>'
              if "picked_scanning" in files else "")

    # 实机游戏内侧栏截图（full_demo_render：先跑两段真实段落，再开侧边栏观察）
    demo_dir = ROOT / "deliverables" / "screenshots_v0.4" / "demo"
    live_figs = []
    for fname, cap in [("panel_psyche_sidebar.png", "侧边栏观察 · 两段真实游戏后（PCG 两层建筑同屏）"),
                       ("panel_psyche_dialog.png", "对话与分析后：歪曲/防御/情绪全链路点亮"),
                       ("panel_psyche_mood.png", "侧栏滚到底：末端心理状态提点 + 观察 + 对话"),
                       ("world_pcg.png", "PCG 无轮廓自由生长建筑（全景 · 体素骨骼素体）"),
                       ("world_pcg_upstairs.png", "聚焦二层卧室区（楼梯可达 · 支撑柱成立）")]:
        fp = demo_dir / fname
        if fp.exists():
            live_figs.append(
                f'<figure><img src="data:image/png;base64,'
                f'{base64.b64encode(fp.read_bytes()).decode("ascii")}"><figcaption>{cap}</figcaption></figure>')
    live = ""
    if live_figs:
        live = ('<section class="card wide" id="live"><header><h2>实机游戏内侧栏截图</h2>'
                '<span class="tag">game_shell → psyche_panel(sidebar) · 真实段落+交互</span></header>'
                f'<div class="strip3">{"".join(live_figs)}</div>'
                '<div class="notes"><div class="row"><b>说明</b><span>不是模态弹窗：精神分析现在是锚定右侧的<b>侧边栏观察</b>，'
                '与 3D 场景同屏对照（数据栏自动让位，可滚动）。演示脚本先真实跑完两段（决策、事件、防御激活全部来自模拟），'
                '再打开侧栏并选中本段防御最活跃的人；对话与分析进一步点亮谱系与末端情绪簇（光晕提点）。'
                '近正面相机 + 防御挂簇让跨层过渡线变成短的"悬挂"连接。</span></div></div></section>')

    stats_lines = re.findall(r"STRATA_STATS (\S+) growth=([\d.]+) nodes=(\d+) links=(\d+) cubes=(\d+)", text)
    stats_rows = "".join(
        f"<tr><td>{c}</td><td>{g}</td><td>{n}</td><td>{l}</td><td>{q}</td></tr>"
        for c, g, n, l, q in stats_lines[:24])

    html = f"""<!doctype html><html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>SHIFT · 分层精神图谱（防御驱动）</title>
<style>
:root{{--bg:#04080a;--panel:#0a1418;--line:#20323a;--text:#e1e3d6;--muted:#8fa3a1;--warm:#d8b47a;--cool:#7fa8b8;--green:#3fae62;--red:#d84a3f}}
*{{box-sizing:border-box}}
body{{margin:0;background:var(--bg);color:var(--text);font-family:"Microsoft YaHei UI",system-ui,sans-serif;line-height:1.7}}
header.top{{padding:36px 40px 18px;border-bottom:1px solid var(--line)}}
h1{{margin:0 0 10px;font-size:28px;color:#dfe4d2;letter-spacing:1px}}
.lede{{color:var(--muted);font-size:14px;max-width:1060px}}
.lede b{{color:var(--text)}}
.legend{{display:flex;gap:18px;flex-wrap:wrap;margin-top:14px;font-size:13px}}
.legend span i{{display:inline-block;width:11px;height:11px;border-radius:2px;margin-right:6px;vertical-align:-1px}}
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
.row{{display:grid;grid-template-columns:64px 1fr;gap:10px;font-size:13.5px;margin:5px 0}}
.row b{{color:var(--muted);font-weight:400}}
.meta b{{color:var(--warm)}}
.wide{{grid-column:1/-1}}
.strip{{display:grid;grid-template-columns:repeat(5,1fr)}}
.strip3{{display:grid;grid-template-columns:repeat(3,1fr)}}
.strip2{{display:grid;grid-template-columns:repeat(2,1fr)}}
.strip figure,.strip3 figure,.strip2 figure{{margin:0;border-right:1px solid var(--line)}}
.strip figure:last-child,.strip3 figure:last-child,.strip2 figure:last-child{{border-right:0}}
figcaption{{font-size:11px;color:var(--muted);padding:6px 10px;border-top:1px solid var(--line)}}
table{{border-collapse:collapse;width:100%;font-size:12.5px}}
td,th{{border-bottom:1px solid var(--line);padding:5px 10px;text-align:left;font-family:Consolas,monospace}}
th{{color:var(--muted);font-weight:400}}
footer{{padding:22px 40px 50px;color:var(--muted);font-size:12.5px;border-top:1px solid var(--line)}}
footer code{{color:#dfe4d2}}
</style></head><body>
<header class="top">
  <h1>分层精神图谱 v5 · 认知沟回 × 精神系谱 × 侧边栏观察</h1>
  <div class="lede">
    两张参考图被完整读死后落到本作数据上：<b>01DCC 三层网络</b>给出信息架构——
    顶层 3 个整合模式（支撑/弹性/失禁）、中层 6 个决策因素（decision_weights_v2）、
    底层 28 个防御机制（defenses.json）；<b>B167 情绪散点</b>给出色彩语言——
    8 个情绪族按效价×唤起铺在黑底上。
    <b>色相与谱系只在激活时染色</b>：休眠防御与未点燃的谱系边退回中性灰。
    <b>v3：跨层虚线改为"过渡"</b>——每条归属边沿主链从起点节点色插值到终点节点色
    （休眠端是灰、点亮端显色，过渡本身讲激活状态），并在 34%/68% 处生出
    <b>螺旋旋转侧枝</b>（出枝方位绕主链连续旋转）；同层符号边的侧枝统一同一套螺旋语法——
    整张图只有一种分形语言：<b>旋转着生长</b>。全图再收紧 ~25%。
    <b>每个人的分形规则不一样</b>（张角随湍流、衰减随控制、深度随经历、密度随疲劳、
    环半径随警觉/退缩），但<b>同一情绪族色相跨人恒定</b>。
    <b>v5：认知行为层 + 沟回 + 深浅分层</b>——在因素与防御之间插入
    <b>8 个 Beck 认知歪曲节点</b>（灾难化/读心/非黑即白/个人化/应该陈述/过滤正面/情绪推理/贴标签），
    数据全部来自 <code>cbt.json</code>：触发/反驳证据 = 游戏真实事件标签，
    NPC 每段结算后<b>自主认知重构</b>（被反驳→沟回变平、自动思维淡出；玩家只能通过对话/安排间接影响）；
    <b>表层（模式/因素/行动）一律灰阶，深层（歪曲→防御→情绪）才显情绪族色相</b>——外显无彩、内里有色；
    深层连线改写为<b>蜿蜒起伏的三排体素沟回带</b>（端点色渐变），自动思维是歪曲节点上的卫星点；
    层距再压 40%。同期：游戏主场景换成 <b>PCG 无轮廓自由生长两层建筑</b>（门图 BFS+双层寻路+楼梯对齐三重验证），
    角色换成 <b>voxel_body 体素骨骼素体</b>（走/站/取物动画）。
    28 个防御全部有<b>游戏内激活区</b>（61 条词表逐条实点燃、零死标签），
    从未激活的会被 activation_zones.json 自动剔除。
    <b>米白行动节点 = 该 NPC 这一段的真实选择</b>，面板每 0.7 秒签名比对持续重进图，
    点击它把场景移到这个人最后在的位置。
  </div>
  <div class="legend">
    <span><i style="background:#3fae62"></i>绿边：共激活 / 缓解</span>
    <span><i style="background:#d84a3f"></i>红边：冲突 / 压制</span>
    <span><i style="background:#70787d"></i>过渡虚线：跨层归属（端点色渐变 + 螺旋侧枝）</span>
    <span><i style="background:#50585c"></i>灰实点：未激活（休眠防御/未点燃谱系）</span>
    <span><i style="background:#d8d2bc"></i>米白：本段行动</span>
    <span><i style="background:#5a4a7e"></i>顶：支撑</span>
    <span><i style="background:#d97b3f"></i>顶：弹性</span>
    <span><i style="background:#4f83b8"></i>顶：失禁</span>
  </div>
</header>
<nav><a href="#r_hypervigilance">警觉</a><a href="#r_social_withdrawal">回避</a><a href="#r_collapsed">崩解</a><a href="#r_helplessness">无助</a><a href="#live">实机</a><a href="#growth">生长</a><a href="#yaws">视角</a><a href="#stats">统计</a></nav>
<main>
{''.join(cards)}
<section class="card wide" id="growth"><header><h2>生长序列</h2><span class="tag">情绪场 → 防御 → 因素/行动 → 模式</span></header>
<div class="strip">{growth}</div>
<div class="notes"><div class="row"><b>说明</b><span>图谱按「情感先于防御、防御先于决策、决策汇成状态」的次序逐层长出：0.18 只有情绪散点场，0.39 防御层带红绿边出现，0.59 因素层与虚线接通，0.79 行动节点亮起，1.00 顶层整合模式收口。</span></div></div></section>
<section class="card wide" id="yaws"><header><h2>固定视角 · 小幅偏航</h2><span class="tag">±35° 上限内</span></header>
<div class="strip3">{yaws}</div>
<div class="notes"><div class="row"><b>说明</b><span>基准 3/4 俯视；按住左键小幅旋转、滚轮推拉，超出被夹住（探针 <code>yaw_clamped</code>）。</span></div></div></section>
{live}
{picked}
<section class="card wide" id="stats"><header><h2>渲染统计</h2><span class="tag">strata-v1</span></header>
<div class="notes"><table>
<tr><th>条件</th><th>生长</th><th>节点</th><th>链路</th><th>体素</th></tr>
{stats_rows}
</table></div></section>
</main>
<footer>{len(files)} 张 · <code>tools/capture_strata.py</code> · <code>prototype/psyche_strata_layout.gd</code> / <code>psyche_strata_view.gd</code> · 面板已接入（psyche_panel 左列 = SubViewport 3D）</footer>
</body></html>"""
    HTML.write_text(html, encoding="utf-8")
    print(f"wrote {HTML} ({HTML.stat().st_size} bytes), {len(files)} images")
    return 0


if __name__ == "__main__":
    sys.exit(main())
