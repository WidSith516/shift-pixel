import sys, json, math
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
from build_pages_v3 import EXTRA


def hsv_hex(h, s, v):
    """HSV -> hex, 与 Godot Color.from_hsv 一致"""
    h = h % 1.0
    i = int(h * 6)
    f = h * 6 - i
    p = v * (1 - s)
    q = v * (1 - f * s)
    t = v * (1 - (1 - f) * s)
    r, g, b = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)][i % 6]
    return "#%02x%02x%02x" % (int(r * 255), int(g * 255), int(b * 255))


def fractal_svg(cx, cy, radius, branches, depth, frag, hue, occl, size=300):
    """生成一个体素分形的 SVG 表示"""
    parts = []
    # 中心（被遮蔽的部分）
    core_r = radius * (0.35 - occl * 0.2)
    parts.append(f'<circle cx="{cx}" cy="{cy}" r="{core_r:.1f}" fill="{hue}" opacity="{1.0 - occl:.2f}"/>')
    # 分支
    for level in range(depth):
        n = branches if level == 0 else max(2, branches - level)
        r = radius * (0.75 - level * 0.15)
        for i in range(n):
            ang = (2 * math.pi * i / n) + level * 0.4
            # 破碎：位置抖动
            jitter = (math.sin(i * 7.3 + level * 3.1) * 0.5 + 0.5) * frag * radius * 0.18
            x = cx + math.cos(ang) * (r + jitter)
            y = cy + math.sin(ang) * (r + jitter)
            box = radius * (0.10 - level * 0.02) * (1 - frag * 0.35)
            if box < 1:
                box = 1
            op = max(0.15, 1.0 - occl * 0.5 - level * 0.18)
            parts.append(f'<rect x="{x-box:.1f}" y="{y-box:.1f}" width="{box*2:.1f}" height="{box*2:.1f}" fill="{hue}" opacity="{op:.2f}" transform="rotate({math.degrees(ang):.1f} {x:.1f} {y:.1f})"/>')
    # 连线
    for i in range(branches):
        ang = 2 * math.pi * i / branches
        x2 = cx + math.cos(ang) * radius * 0.7
        y2 = cy + math.sin(ang) * radius * 0.7
        parts.append(f'<line x1="{cx}" y1="{cy}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{hue}" stroke-width="0.8" opacity="0.25"/>')
    return "\n".join(parts)


# 预置几个典型状态
PROFILES = [
    {"name": "过度警觉 · 高防御", "h": 0.55, "s": 0.28, "v": 0.55, "branches": 6, "depth": 5, "frag": 0.72, "occl": 0.65},
    {"name": "情感麻木 · 低开放", "h": 0.42, "s": 0.10, "v": 0.48, "branches": 3, "depth": 6, "frag": 0.55, "occl": 0.72},
    {"name": "依恋焦虑 · 高张力", "h": 0.92, "s": 0.34, "v": 0.62, "branches": 7, "depth": 4, "frag": 0.68, "occl": 0.48},
    {"name": "稳定 · 低防御", "h": 0.31, "s": 0.18, "v": 0.76, "branches": 4, "depth": 2, "frag": 0.12, "occl": 0.10},
]

S = []

# 屏 1：图谱总览（4 个实际渲染的分形）
cards = ""
for i, p in enumerate(PROFILES):
    hue = hsv_hex(p["h"], p["s"], p["v"])
    svg = fractal_svg(150, 150, 110, p["branches"], p["depth"], p["frag"], hue, p["occl"])
    cards += f'''
    <div class="pcard">
     <svg viewBox="0 0 300 300" style="width:100%;aspect-ratio:1">{svg}</svg>
     <div class="pname">{p["name"]}</div>
     <div class="pmeta">
      <span class="phue" style="background:{hue}"></span>
      <span>{hue}</span>
     </div>
    </div>'''

S.append(f"""
<section class="screen">
 <div class="head"><span class="idx">01 / 06</span><h1>精神图谱</h1><div class="rule"></div><span class="lbl">色相 + 分形</span></div>
 <div class="body">
  <div class="pgrid">{cards}</div>
  <div style="margin-top:12px;color:#5f7271;font-size:12.5px;text-align:center">
   同一个人在不同时刻会画成不同的图。不是诊断，是可观察的状态。
  </div>
 </div>
</section>""")

# 屏 2：色相是连续的
S.append("""
<section class="screen">
 <div class="head"><span class="idx">02 / 06</span><h1>色相</h1><div class="rule"></div><span class="lbl">连续色域</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>不是离散标签，是连续过渡</h3>
   <div class="huebar">
    <div class="hseg" style="background:#87af79">冷·静</div>
    <div class="hseg" style="background:#6f8f7e">冷·紧</div>
    <div class="hseg" style="background:#8a8a6a">中性</div>
    <div class="hseg" style="background:#a08a5c">暖·低</div>
    <div class="hseg" style="background:#b08a50">暖·开</div>
    <div class="hseg" style="background:#8a6a5c">沉</div>
    <div class="hseg" style="background:#7a5560">锐</div>
   </div>
   <div style="margin-top:24px;color:#8fa5a3;font-size:13.5px;line-height:2">
    色相 = 张力×0.55 + 温暖×0.08 + 愤怒×0.95 + 中性×0.33 的加权平均<br>
    不是「红=愤怒」这种映射。同一个人紧张与平静之间是渐变，不是跳变。
   </div>
  </div>
 </div>
</section>""")

# 屏 3：分形结构
S.append("""
<section class="screen">
 <div class="head"><span class="idx">03 / 06</span><h1>分形</h1><div class="rule"></div><span class="lbl">读结构</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>四个参数</h3>
    <table>
     <tr><th>参数</th><th>由什么决定</th><th>视觉</th></tr>
     <tr><td>分支数</td><td>心理复杂度</td><td>2–8 条</td></tr>
     <tr><td>递归深度</td><td>防御强度</td><td>2–6 层</td></tr>
     <tr><td>破碎度</td><td>防御×0.7</td><td>位置抖动</td></tr>
     <tr><td>遮蔽</td><td>防御×0.6</td><td>中心被盖住</td></tr>
    </table>
   </div>
   <div class="chart"><h3>怎么读</h3>
    <div class="legend" style="flex-direction:column;gap:12px;font-size:13.5px">
     <div>分支多 = 想得多</div>
     <div>层次深 = 包得紧</div>
     <div>碎片多 = 撑不住</div>
     <div>中心暗 = 看不见里面</div>
     <div style="color:#9ed3b4;margin-top:8px"><b>不是分数，是形状</b></div>
    </div>
   </div>
  </div>
 </div>
</section>""")

# 屏 4：三层节点（参考 R01）
S.append("""
<section class="screen">
 <div class="head"><span class="idx">04 / 06</span><h1>三层</h1><div class="rule"></div><span class="lbl">谁看得到什么</span></div>
 <div class="body">
  <div class="lay3d">
   <div class="l3 l3a">
    <div class="l3t">第一层 · 可观察</div>
    <div class="l3c">走进门先看出口 · 手在抖 · 不说话 · 重做一遍 · 坐角落</div>
    <div class="l3v">所有人可见</div>
   </div>
   <div class="l3 l3b">
    <div class="l3t">第二层 · 关系</div>
    <div class="l3c">防御（扫描 0.7 / 检查 0.5）· 关系状态</div>
    <div class="l3v">要接触才知道</div>
   </div>
   <div class="l3 l3c">
    <div class="l3t">第三层 · 内在</div>
    <div class="l3c">（永不直接可见）</div>
    <div class="l3v">永远看不到</div>
   </div>
  </div>
  <div class="chart" style="height:90px">
   <h3>参考 R01</h3>
   <div class="legend" style="color:#8fa5a3"><div>三层特征节点与连线</div><div>只提取层级、分组、连线可读性</div></div>
  </div>
 </div>
</section>""")

# 屏 5：时间变化
S.append("""
<section class="screen">
 <div class="head"><span class="idx">05 / 06</span><h1>变化</h1><div class="rule"></div><span class="lbl">同一人不同时刻</span></div>
 <div class="body">
  <div class="row">
   <div class="chart"><h3>第 1 时刻</h3>
    <div style="text-align:center"><span class="dot" style="background:#87af79"></span></div>
    <div class="legend" style="flex-direction:column;gap:8px;margin-top:14px;font-size:13px">
     <div>色相 #87af79</div><div>破碎 0.12</div><div>遮蔽 0.10</div>
    </div>
   </div>
   <div class="chart"><h3>第 9 时刻</h3>
    <div style="text-align:center"><span class="dot" style="background:#575f70"></span></div>
    <div class="legend" style="flex-direction:column;gap:8px;margin-top:14px;font-size:13px">
     <div>色相 #575f70</div><div>破碎 0.84</div><div>遮蔽 0.72</div>
    </div>
   </div>
   <div class="chart"><h3>读法</h3>
    <div class="legend" style="flex-direction:column;gap:10px;font-size:13px;color:#e39a86">
     <div>颜色往冷紫走</div>
     <div>碎得更厉害了</div>
     <div>里面更看不到了</div>
    </div>
   </div>
  </div>
 </div>
</section>""")

# 屏 6：两人色相关系
S.append("""
<section class="screen">
 <div class="head"><span class="idx">06 / 06</span><h1>两个人</h1><div class="rule"></div><span class="lbl">色相距离</span></div>
 <div class="body">
  <div class="chart" style="flex:1">
   <h3>色相差 → 关系读法</h3>
   <table>
    <tr><th>色相差</th><th>读法</th><th>表现</th></tr>
    <tr><td>&lt; 0.08</td><td>同色域</td><td>不用解释就懂，也可能一起沉</td></tr>
    <tr><td>0.08–0.2</td><td>接近</td><td>能说上话</td></tr>
    <tr><td>0.2–0.4</td><td>有距离</td><td>要说清楚得多花力气</td></tr>
    <tr><td>&gt; 0.4</td><td>对比色</td><td>放在一起会刺眼</td></tr>
   </table>
   <div style="margin-top:24px;color:#8fa5a3;font-size:13.5px">
    这不是「合拍度分数」。是两个颜色放在一起时的视觉效果。<br>
    同色的人可能互相强化坏状态；对比色的人可能互相刺，也可能互补。
   </div>
  </div>
 </div>
</section>""")

CSS = """
.pgrid{display:grid;grid-template-columns:repeat(4,1fr);gap:14px;flex:1}
.pcard{background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:12px;display:flex;flex-direction:column;gap:8px}
.pname{font-size:13px;color:var(--text);text-align:center}
.pmeta{display:flex;align-items:center;gap:8px;justify-content:center;font-family:Consolas;font-size:11.5px;color:var(--dim)}
.phue{width:14px;height:14px;border-radius:3px;display:inline-block}
.huebar{display:flex;border-radius:8px;overflow:hidden;height:80px}
.hseg{flex:1;display:flex;align-items:center;justify-content:center;font-size:12px;color:#fff;text-shadow:0 1px 2px rgba(0,0,0,.6)}
.lay3d{display:flex;flex-direction:column;gap:12px;flex:1;justify-content:center}
.l3{padding:16px 20px;border-radius:9px;border:1px solid var(--line)}
.l3a{background:#1a3028;border-color:#3d6b58}
.l3b{background:#231d12;border-color:#5c502f}
.l3c{background:#1a1a1a;border-color:#333;opacity:.75}
.l3t{font-size:14px;color:var(--text);margin-bottom:6px}
.l3c{font-size:12.5px;color:#8fa5a3;line-height:1.7}
.l3v{font-size:11px;color:var(--dim);margin-top:6px;text-align:right}
.dot{display:inline-block;width:80px;height:80px;border-radius:50%}
"""

ICONS = [
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="3"/><path d="M12 3 V6 M12 18 V21 M3 12 H6 M18 12 H21"/><circle cx="12" cy="12" r="8"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M3 12 H21"/><circle cx="6" cy="12" r="3" fill="currentColor"/><circle cx="12" cy="12" r="3" fill="currentColor"/><circle cx="18" cy="12" r="3" fill="currentColor"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M12 3 L18 9 L12 15 L6 9 Z"/><path d="M12 15 L15 18 L12 21 L9 18 Z"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="6"/><circle cx="12" cy="12" r="3"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 12 H20 M4 6 H14 M4 18 H10"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="7" cy="12" r="4"/><circle cx="17" cy="12" r="4"/></svg>',
]
TITLES = ["图谱","色相","分形","三层","变化","两人"]

html = shell("精神图谱", len(S), "\n".join(S))
html = html.replace("</style>", EXTRA + CSS + "</style>", 1)
html = html.replace("<script>", "<script>window.__ICONS__=" + json.dumps(ICONS, ensure_ascii=False) + ";window.__TITLES__=" + json.dumps(TITLES, ensure_ascii=False) + ";\n", 1)
html = html.replace("<style>", "<style>\n@font-face{font-family:'SHIFT-CJK';src:url('font.ttf') format('truetype');font-display:swap}\n", 1)
html = html.replace('"Microsoft YaHei UI","Microsoft YaHei",sans-serif', '"SHIFT-CJK","Microsoft YaHei UI","Microsoft YaHei",sans-serif')
(OUT/"psyche_graph.html").write_text(html, encoding="utf-8")
print("psyche_graph.html", len(html))
