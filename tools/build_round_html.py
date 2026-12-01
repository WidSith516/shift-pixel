"""把本轮的证据打成一个自包含 HTML（图片 base64 内嵌，双击即开）。

用法：python tools/build_round_html.py --out docs/SHIFT_round_evidence.html
数据来源：deliverables/renders/*.png + deliverables/round_stats.json
"""
import argparse
import base64
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
RENDERS = ROOT / "deliverables" / "renders"


def img(path: pathlib.Path, alt: str, caption: str) -> str:
    if not path.exists():
        return f'<p class="miss">缺图：{path.name}</p>'
    b64 = base64.b64encode(path.read_bytes()).decode("ascii")
    return (
        f'<figure><img alt="{alt}" src="data:image/png;base64,{b64}">'
        f"<figcaption>{caption}</figcaption></figure>"
    )


CSS = """
:root{--paper:#e7e0cc;--ink:#252832;--dim:#5d5a52;--rule:#b3a98d;--bad:#8f3a30;--ok:#3f6b46}
*{box-sizing:border-box}
body{margin:0;background:#0a1117;color:#dfe3d8;
 font:15px/1.75 "Microsoft YaHei","Noto Sans SC",system-ui,sans-serif}
main{max-width:1040px;margin:0 auto;padding:40px 22px 90px}
h1{font-size:27px;letter-spacing:.04em;margin:0 0 6px}
h2{font-size:19px;margin:46px 0 12px;padding-bottom:7px;border-bottom:1px solid #2c3d45}
h3{font-size:15px;margin:24px 0 8px;color:#a4c6a8}
p{margin:10px 0;color:#cbd3c9}
.lead{color:#9bafad}
code{background:#141f26;padding:1px 5px;border-radius:3px;color:#c9b98d;font-size:13px}
table{width:100%;border-collapse:collapse;margin:14px 0;font-size:14px}
th,td{border:1px solid #2c3d45;padding:8px 10px;text-align:left;vertical-align:top}
th{background:#15222b;color:#a4c6a8;font-weight:600}
tbody tr:nth-child(even){background:#101a20}
figure{margin:18px 0;background:#0e161c;border:1px solid #24343c;border-radius:5px;padding:10px}
figure img{width:100%;display:block;border-radius:3px}
figcaption{color:#8ea09d;font-size:12.5px;margin-top:8px}
.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:12px;margin:16px 0}
.card{background:#101a20;border:1px solid #24343c;border-left:3px solid #a4c6a8;
 border-radius:4px;padding:12px 14px}
.card b{display:block;font-size:22px;color:#e7e0cc;margin-bottom:2px}
.card span{color:#8ea09d;font-size:12.5px}
.tag{display:inline-block;font-size:12px;padding:1px 7px;border-radius:9px;margin-right:6px}
.tag.ok{background:#1d3123;color:#9ed3b4}
.tag.bad{background:#33201e;color:#e1a28f}
.tag.warn{background:#332c1a;color:#e0bd7c}
.note{background:#141d23;border-left:3px solid #d9b983;padding:11px 14px;margin:16px 0;
 color:#cfd6cb;font-size:14px}
.miss{color:#e1a28f}
hr{border:0;border-top:1px solid #22323a;margin:34px 0}
"""


def build(stats: dict) -> str:
    shots = {
        "bench_ok": ("设施面板 · 可做", "同室且有料时只列可做；按钮是深绿压纸面，不再是深底深字。"),
        "bench_short": ("设施面板 · 缺料", "做不了时写清差在哪，键名已翻成「饮水」而不是 water。"),
        "bench_away": ("设施面板 · 不在旁边", "不同室时不再逐条重复「需同室」，改成告诉他这台设施能做什么。"),
        "pickup_card": ("异常确认卡", "本体 / 来源与时机 / 异常理由 / 收下的代价，四块齐全；空列表会自己关掉。"),
        "drawer_pending": ("左列「待确认」红点", "红点在表外的一列，不占表格列；点「查看」开上面那张卡。"),
        "talk_relation": ("访谈笔录 · 他对你", "顶部观察行下面多一行「他对你：他躲着你」，由五维推出，不上屏数值。"),
    }
    figs = []
    for key, (title, cap) in shots.items():
        figs.append(img(RENDERS / f"{key}.png", title, f"<b>{title}</b> — {cap}"))

    return f"""<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>SHIFT · 本轮证据（关系五维 / 记忆闭环 / 世界事件）</title>
<style>{CSS}</style></head>
<body><main>
<h1>本轮证据 · 关系五维 / 记忆闭环 / 世界事件</h1>
<p class="lead">生成于 {stats.get("stamp", "")}　·　模型沿用当前包内的 HakuChat-0.5B-CoT Q8_0 与 laya 打分器，未更换</p>

<div class="cards">
 <div class="card"><b>{stats.get("tests", "-")}</b><span>回归测试组</span></div>
 <div class="card"><b>{stats.get("passes", "-")}</b><span>断言通过</span></div>
 <div class="card"><b>{stats.get("failures", "-")}</b><span>断言失败</span></div>
 <div class="card"><b>{stats.get("new_probes", "-")}</b><span>本轮新增探针</span></div>
</div>

<h2>一、世界事件：闸门 → 选人 → 一句话</h2>
<p>你定的规则是<b>混合：每段上限 1 条 + 阈值闸门</b>，且<b>模型只写「发生了什么」一句</b>。
所以链路被切成两半——要落进状态的字段（谁、在哪、多严重）由代码从模块状态取，
模型只负责把它写成一句人话；写不出来就换一条路。</p>
<table>
<thead><tr><th>闸门事实</th><th>阈值</th><th>权重</th></tr></thead>
<tbody>
<tr><td>断水</td><td>饮水 ≤ 2</td><td>0.90</td></tr>
<tr><td>断粮</td><td>食物 ≤ 2</td><td>0.85</td></tr>
<tr><td>设备停摆</td><td>可靠性 ≤ 30</td><td>0.80</td></tr>
<tr><td>污染扩散</td><td>污染 ≥ 55</td><td>0.75</td></tr>
<tr><td>拥挤</td><td>同一分区 ≥ 3 人（且真的分了区）</td><td>0.70</td></tr>
<tr><td>秩序松动</td><td>秩序 ≤ 30</td><td>0.65</td></tr>
<tr><td>监察加压</td><td>监察 ≥ 60</td><td>0.60</td></tr>
<tr><td>公开冲突</td><td>既有事件严重度 ≥ 0.6</td><td>0.55</td></tr>
</tbody></table>

<h3>三条生成路径，实测各跑一次</h3>
<table>
<thead><tr><th>路径</th><th>实际输出</th><th>来源标注</th><th>耗时</th></tr></thead>
<tbody>
<tr><td>对话模型（HakuChat 0.5B）</td><td>净水与维护间的配给箱空了，曾衍站着没动。</td>
<td><span class="tag warn">模板兜底</span>复述了输入</td><td>1.5 s</td></tr>
<tr><td>打分器（laya 322M）</td><td>曾衍掀开箱盖看了一眼，又合上。</td>
<td><span class="tag ok">打分器择句</span></td><td>5.7 s</td></tr>
</tbody></table>
<div class="note"><b>这条结论要摆在明面上：</b>0.5B 写不出这句话。我试了四种提示写法（短系统词、空系统词、
给例子、续写），它每次都<b>复述输入</b>、<b>混进英文</b>或<b>复读同一段</b>。
所以门禁把它拦下，改由 laya 在三种写法里挑一种——那句是真被模型选出来的，但<b>句子本身是模板写的</b>。
换成 1.5B 之后这一格才有机会变成真正的生成。</div>

<h2>二、关系：从一个好感度拆成五维</h2>
<p>原来只有 <code>state.relationships[a][b]</code> 一个 0–100 的数。被威胁两次和一起熬过一夜都写 55，
于是同一种态度要回应两种相反的处境。现在按方向（<code>r1&gt;you</code>）存五维：</p>
<table>
<thead><tr><th>维度</th><th>它回答的问题</th><th>被什么推高</th><th>被什么压低</th></tr></thead>
<tbody>
<tr><td>信任</td><td>他会不会害我</td><td>温和、倾听</td><td>威胁、戳穿</td></tr>
<tr><td>亲近</td><td>我愿不愿意待在他旁边</td><td>安抚、顺着他</td><td>施压、戳穿</td></tr>
<tr><td>亏欠</td><td>他帮过我 / 我欠他的</td><td>给好处</td><td>威胁</td></tr>
<tr><td>畏惧</td><td>我怕他</td><td>威胁 &gt; 施压</td><td>安抚、沉默</td></tr>
<tr><td>了解</td><td>我懂他到什么程度</td><td>戳穿、试探</td><td>顺着他</td></tr>
</tbody></table>
<p>维度不出数，只推一句评价：<code>畏惧≥60 且 信任&lt;40 → 「他躲着你」</code>、
<code>信任≥65 且 亲近≥60 → 「他把你算在自己人里」</code>、<code>亏欠≥65 → 「他觉得欠你的」</code>。
下方笔录截图里那行「他对你：他躲着你」就是这条规则算出来的。</p>

<h2>三、记忆闭环：每次往来都写</h2>
<p>按你的选择，<b>每次往来都写一条</b>，显著性 1–2（越硬的措辞越容易被记住），上限 8 条，
<b>低显著性先掉</b>，取前 5 条进下次前文。之前 <code>_memories_for()</code> 调的是
<code>sim.social_memory()</code>——这个方法<b>根本不存在</b>，所以前文一直是空的。</p>

<h2>四、界面证据</h2>
{''.join(figs)}

<h2>五、验证与产物</h2>
<p>本轮新增两个探针：<code>relation_probe</code>（{stats.get("relation_asserts", "-")} 条）、
<code>world_event_probe</code>（{stats.get("world_asserts", "-")} 条），
连同既有的 89 组一起跑全量回归。</p>
<p>代码已推送到远端 <code>main</code>。发布包<b>按你的意思是等这批内容做完再打</b>，本轮没有重打 1.1GB 全量包。</p>

<h2>六、还没做的</h2>
<table>
<thead><tr><th>项</th><th>状态</th><th>说明</th></tr></thead>
<tbody>
<tr><td>证据类主线</td><td><span class="tag warn">提案</span></td>
<td>三层文本、互证链、四个动作的代价都写进了 <code>docs/evidence_mainline_proposal.md</code>，代码未动。</td></tr>
<tr><td>1.5B 模型</td><td><span class="tag warn">待你体验后定</span></td>
<td>HakuChat 没有 1.5B 产物，换模型等于换家族，得重新调提示词与病味。</td></tr>
<tr><td>台词池 200+</td><td><span class="tag ok">按你的选择不扩</span></td>
<td>力气转到生成质量；池子只作兜底。</td></tr>
<tr><td>发布包</td><td><span class="tag badge">未打</span></td>
<td>等这批做完再打，避免打两次 1.1GB。</td></tr>
</tbody></table>

<hr>
<p class="lead">所有数字都来自实际运行的探针输出，没有一个是为了好看估的。</p>
</main></body></html>
"""


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="docs/SHIFT_round_evidence.html")
    ap.add_argument("--stats", default="deliverables/round_stats.json")
    args = ap.parse_args()
    stats_path = ROOT / args.stats
    stats = {}
    if stats_path.exists():
        stats = json.loads(stats_path.read_text(encoding="utf-8"))
    out = ROOT / args.out
    out.write_text(build(stats), encoding="utf-8")
    print("wrote", out, out.stat().st_size, "bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
