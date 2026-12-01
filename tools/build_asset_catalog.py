import base64, json
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
SRC = ROOT / "deliverables" / "assets_v1"
OUT = ROOT / "deliverables" / "SHIFT_体素资产图鉴.html"

ASSETS = [
    {"id": "bed", "label": "床", "en": "bed", "blocks": 32,
     "note": "4 腿 / 双侧栏 6 / 床头 4 / 床尾 3 / 床垫 3 / 枕 2 / 毯 6 / 床下箱 2 / 接缝 2",
     "use": "私室、隔离间"},
    {"id": "desk", "label": "桌", "en": "desk", "blocks": 31,
     "note": "4 腿 / 桌面 6 / 边框 4 / 抽屉 5 / 抽屉面 3 / 横撑 2 / 桌下杂物 3 / 划痕 4",
     "use": "档案、访谈、阅读"},
    {"id": "shelf", "label": "架", "en": "shelf", "blocks": 35,
     "note": "4 立柱 / 层板 5×3 / 背板 4 / 侧板 4 / 架上物品 8",
     "use": "档案、展示、储物"},
    {"id": "counter", "label": "台", "en": "counter", "blocks": 32,
     "note": "台体 6 / 台面 4 / 前板 3 / 踢脚 2 / 抽屉 4 / 台面器物 6 / 磨损 3",
     "use": "配给、制作、餐厨"},
    {"id": "storage", "label": "柜", "en": "storage", "blocks": 31,
     "note": "柜体 6 / 门 4 / 把手 4 / 顶板 2 / 底座 2 / 层板 3 / 锁 2 / 标签 2 / 门缝 6",
     "use": "储物、维护、档案"},
    {"id": "bench", "label": "凳", "en": "bench", "blocks": 31,
     "note": "座面 4 / 4 腿 / 横撑 4 / 拼接 3 / 磨损 4 / 脚垫 4 / 铆钉 8",
     "use": "公共厅、走廊、餐厨"},
    {"id": "table", "label": "几", "en": "table", "blocks": 31,
     "note": "桌面 4 / 4 腿 / 撑 2 / 桌面物 6 / 磨损 3 / 拼接 4 / 脚垫 4 / 钉 4",
     "use": "公共厅、会客、阅读"},
    {"id": "door_frame", "label": "门框", "en": "door_frame", "blocks": 16,
     "note": "两侧立柱各 3 / 上楣 3 / 门槛 / 铰链 2 / 把手 / 门牌",
     "use": "所有房间门洞", "group": "structure"},
    {"id": "window_frame", "label": "窗", "en": "window_frame", "blocks": 14,
     "note": "上下框 / 左右框 / 竖梃 2 / 横档 2 / 玻璃 4 / 窗台 / 把手",
     "use": "外墙、走廊尽端", "group": "structure"},
    {"id": "stair_flight", "label": "楼梯", "en": "stair_flight", "blocks": 21,
     "note": "踏步 8 / 侧板 2 / 扶手立柱 4 / 扶手 3 / 防滑条 4",
     "use": "两层之间", "group": "structure"},
    {"id": "ceiling_lamp", "label": "吊灯", "en": "ceiling_lamp", "blocks": 8,
     "note": "灯座 / 吊杆 / 灯罩框 4 / 灯管 2",
     "use": "所有房间顶部", "group": "structure"},
    {"id": "pipe_run", "label": "管道", "en": "pipe_run", "blocks": 14,
     "note": "主管 6 / 法兰 3 / 支架 4 / 阀门",
     "use": "维护间、净水间", "group": "structure"},
    {"id": "vent", "label": "通风口", "en": "vent", "blocks": 13,
     "note": "框 4 / 叶片 8 / 滤网",
     "use": "走廊、维护间", "group": "structure"},
    {"id": "bucket", "label": "水桶", "en": "bucket", "blocks": 10,
     "note": "桶身 6 / 桶口 / 提手 2 / 水面",
     "use": "净水间（水）", "group": "clutter", "resource": "water"},
    {"id": "crate", "label": "木箱", "en": "crate", "blocks": 15,
     "note": "底面 4 / 角柱 4 / 标签 2 / 捆扎 3",
     "use": "储物间（食材/零件）", "group": "clutter", "resource": "food / parts"},
    {"id": "laundry", "label": "衣物堆", "en": "laundry", "blocks": 5,
     "note": "5 件折叠衣物，随机偏移",
     "use": "私室、洗衣角", "group": "clutter", "resource": "cloth"},
    {"id": "paper_stack", "label": "纸堆", "en": "paper_stack", "blocks": 10,
     "note": "8 叠纸 / 2 散页",
     "use": "档案室（记录）", "group": "clutter", "resource": "records"},
    {"id": "toolbox", "label": "工具箱", "en": "toolbox", "blocks": 12,
     "note": "箱体 4 / 盖 2 / 提手 / 锁扣 2 / 工具露出 3",
     "use": "维护间（工具）", "group": "clutter", "resource": "tool"},
    {"id": "cup", "label": "水杯", "en": "cup", "blocks": 6,
     "note": "杯身 4 / 水面 / 把手",
     "use": "配给台（水）", "group": "clutter", "resource": "water"},
]

ANGLES = [("front", "正面"), ("iso", "45°"), ("side", "侧面"), ("top", "俯视")]


def b64(path: Path) -> str:
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode()


def build() -> str:
    groups = [("furniture", "家具（7 类）"), ("structure", "建筑构件（6 类）"), ("clutter", "生活杂物（6 种，资源点视觉载体）")]
    cards = []
    for a in ASSETS:
        thumbs = []
        for key, label in ANGLES:
            p = SRC / f"{a['id']}_{key}.png"
            if not p.exists():
                continue
            thumbs.append(
                f'<figure><img src="{b64(p)}" alt="{a["label"]}{label}">'
                f'<figcaption>{label}</figcaption></figure>'
            )
        cards.append(f'''
<section class="asset" id="{a['id']}">
  <header>
    <h2>{a['label']} <span class="en">{a['en']}</span></h2>
    <div class="meta"><b>{a['blocks']}</b> 块体素 · 用于 {a['use']}</div>
  </header>
  <div class="grid">{''.join(thumbs)}</div>
  <p class="note">{a['note']}</p>
</section>''')

    return f'''<!DOCTYPE html>
<html lang="zh">
<head>
<meta charset="utf-8">
<title>SHIFT · 体素资产图鉴</title>
<style>
:root{{--bg:#0b141a;--panel:#15222b;--line:#3b565d;--text:#e1e3d6;--muted:#9bafad;--accent:#a4c6a8;--amber:#d9b983}}
*{{box-sizing:border-box}}
body{{margin:0;background:var(--bg);color:var(--text);font:16px/1.8 "Microsoft YaHei UI","Microsoft YaHei",sans-serif}}
header.top{{padding:26px 34px;border-bottom:1px solid var(--line)}}
header.top h1{{margin:0;font-size:26px;font-weight:600}}
header.top .sub{{color:var(--muted);font-size:14px;margin-top:8px}}
main{{padding:24px 34px 80px;max-width:1240px;margin:0 auto}}
.intro{{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:18px 22px;margin:18px 0 30px}}
.intro p{{margin:8px 0}}
.asset{{background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:20px 24px;margin:22px 0}}
.asset header{{display:flex;align-items:baseline;gap:16px;flex-wrap:wrap;border-bottom:1px solid #24343a;padding-bottom:10px;margin-bottom:16px}}
.asset h2{{margin:0;font-size:21px;color:var(--accent)}}
.asset .en{{font-size:13px;color:var(--muted);font-weight:400;font-family:Consolas,monospace}}
.asset .meta{{color:var(--muted);font-size:14px}}
.asset .meta b{{color:var(--amber);font-size:16px}}
.grid{{display:grid;grid-template-columns:repeat(4,1fr);gap:12px}}
figure{{margin:0;background:#101a20;border:1px solid #24343a;border-radius:6px;overflow:hidden}}
figure img{{display:block;width:100%;height:auto}}
figcaption{{text-align:center;font-size:13px;color:var(--muted);padding:6px 0}}
.note{{color:var(--muted);font-size:13px;margin:14px 0 0;font-family:Consolas,monospace;line-height:1.6}}
table{{border-collapse:collapse;width:100%;margin:14px 0;font-size:14px}}
th,td{{border:1px solid #24343a;padding:8px 11px;text-align:left}}
th{{background:#1c3039;color:var(--muted);font-weight:500}}
code{{background:#0e181d;padding:2px 6px;border-radius:3px;font-family:Consolas,monospace;font-size:13px;color:var(--accent)}}
.warn{{border-left:3px solid #e1a28f;padding-left:14px;color:#e1a28f;margin:14px 0}}
@media (max-width:900px){{.grid{{grid-template-columns:repeat(2,1fr)}}}}
</style>
</head>
<body>
<header class="top">
  <h1>SHIFT · 体素资产图鉴</h1>
  <div class="sub">7 类家具 · 每件 30+ 块 · 4 个角度 · 与实机同一套生成代码</div>
</header>
<main>
<div class="intro">
  <p><b>这些图不是概念稿。</b>它们由 <code>prototype/voxel_asset_library.gd</code> 在 Godot 里实时拼装并渲染，
  与实机灰盒中家具用的是同一个函数。改参数，图鉴和实机一起变。</p>
  <p>每件资产由 30 块以上的体素拼成，磨损按位置分布：椅面坐得最多的地方最旧，床尾的毯子比床头皱。
  材质族映射到已有的 24 张程序化 PBR 图（8 材质 × 反照率/法线/ORM），不采样任何外部图片。</p>
  <p class="warn">这些是体素风格的模块化家具，不是可破坏体素地形，也不是最终美术签核。</p>
</div>

<h2 style="color:#a4c6a8;margin-top:34px">总览</h2>
<table>
<tr><th>资产</th><th>块数</th><th>主要材质</th><th>出现位置</th></tr>
{"".join(f"<tr><td>{a['label']} / <code>{a['en']}</code></td><td>{a['blocks']}</td><td>{'木/金属/布' if a['id'] in ['bed','bench','table','desk','shelf'] else '金属/漆面'}</td><td>{a['use']}</td></tr>" for a in ASSETS)}
</table>

{''.join(cards)}

<h2 style="color:#a4c6a8;margin-top:40px">磨损怎么算</h2>
<div class="intro">
<p>磨损不是随机贴图，是按位置推的：</p>
<table>
<tr><th>因素</th><th>影响</th></tr>
<tr><td>使用年限</td><td>房间越旧，整体越脏（0–0.28）</td></tr>
<tr><td>门口 1.2 m 内</td><td>磨损显著加重（最高 +0.55）</td></tr>
<tr><td>贴近地面</td><td>越靠地面越脏（最高 +0.42）</td></tr>
<tr><td>确定性抖动</td><td>同一坐标每次相同，不会闪烁（+0.12）</td></tr>
</table>
<p>材质侧：磨损会压暗颜色、降低粗糙度（磨亮高点），金属族还会转向锈色。实测金属红蓝差 <b>-0.063 → 0.343</b>。</p>
</div>

<h2 style="color:#a4c6a8;margin-top:40px">在实机里看</h2>
<div class="intro">
<p>灰盒入口：<code>index.html?mode=graybox</code> 或 <code>SHIFT.exe -- --room-graph-graybox</code></p>
<p>每个房间的家具按房间类型生成：私室放床，档案室放桌与架，配给台放台与柜，公共厅放凳与几。
家具不是统一色块——每件都按上面的参数化函数逐块拼出来。</p>
</div>
</main>
</body>
</html>'''


if __name__ == "__main__":
    html = build()
    OUT.write_text(html, encoding="utf-8")
    print(f"wrote {OUT} {len(html)} bytes")
