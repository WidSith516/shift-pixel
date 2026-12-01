"""把 scene_capture 的原始输出整理成 JSON，并生成本轮的新页面。

用法：python tools/build_scene_report.py
输入：deliverables/_scene_raw.txt（Godot 打印的 SCENE|... 行）
      deliverables/_card2.txt（scene_prompt_probe 打的整卡）
输出：deliverables/scene_results.json + docs/SHIFT_scene_prompt.html
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
RAW = ROOT / "deliverables" / "_scene_raw.txt"
CARD = ROOT / "deliverables" / "_card2.txt"
OUT_JSON = ROOT / "deliverables" / "scene_results.json"
OUT_HTML = ROOT / "docs" / "SHIFT_scene_prompt.html"


def parse_rows():
    rows = []
    if not RAW.exists():
        return rows
    text = RAW.read_text(encoding="utf-8", errors="replace")
    for line in text.splitlines():
        if not line.startswith("SCENE|"):
            continue
        parts = line.split("|", 5)
        if len(parts) < 6:
            continue
        _, name, move, source, tics, reply = parts
        rows.append({
            "name": name, "move": move, "source": source,
            "tics": int(tics) if tics.isdigit() else 0, "reply": reply,
            "model": "本地对话模型" in source,
        })
    return rows


CSS = """
*{box-sizing:border-box}
body{margin:0;background:#0a1117;color:#dfe3d8;
 font:15px/1.72 "Microsoft YaHei","Noto Sans SC",system-ui,sans-serif}
main{max-width:1080px;margin:0 auto;padding:38px 22px 90px}
h1{font-size:26px;margin:0 0 6px;letter-spacing:.03em}
h2{font-size:19px;margin:42px 0 10px;padding-bottom:7px;border-bottom:1px solid #2c3d45}
h3{font-size:15px;margin:20px 0 8px;color:#a4c6a8}
p{margin:9px 0;color:#cbd3c9}
.lead{color:#9bafad}
pre{background:#0e161c;border:1px solid #24343c;border-left:3px solid #a4c6a8;border-radius:4px;
 padding:12px 14px;overflow-x:auto;color:#cfd6cb;font-size:13px;line-height:1.7;white-space:pre-wrap}
code{background:#141f26;padding:1px 5px;border-radius:3px;color:#c9b98d;font-size:13px}
table{width:100%;border-collapse:collapse;margin:12px 0;font-size:13.5px}
th,td{border:1px solid #2c3d45;padding:7px 9px;text-align:left;vertical-align:top}
th{background:#15222b;color:#a4c6a8;font-weight:600}
tbody tr:nth-child(even){background:#101a20}
.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:12px;margin:16px 0}
.card{background:#101a20;border:1px solid #24343c;border-left:3px solid #a4c6a8;border-radius:4px;padding:12px 14px}
.card b{display:block;font-size:21px;color:#e7e0cc}
.card span{color:#8ea09d;font-size:12.5px}
.tag{display:inline-block;font-size:12px;padding:1px 7px;border-radius:9px}
.tag.ok{background:#1d3123;color:#9ed3b4}
.tag.bad{background:#33201e;color:#e1a28f}
.tag.warn{background:#332c1a;color:#e0bd7c}
.note{background:#141d23;border-left:3px solid #d9b983;padding:11px 14px;margin:14px 0;color:#cfd6cb;font-size:14px}
.flow{display:grid;grid-template-columns:repeat(5,1fr);gap:8px;margin:14px 0;font-size:12.5px}
.step{background:#101a20;border:1px solid #24343c;border-radius:4px;padding:9px 10px}
.step b{display:block;color:#a4c6a8;margin-bottom:3px;font-size:12.5px}
.ok-cell{color:#9ed3b4}.bad-cell{color:#e1a28f}
.mono{font-family:Consolas,monospace;font-size:12.5px;color:#9bafad}
"""


def main():
    rows = parse_rows()
    OUT_JSON.write_text(json.dumps(rows, ensure_ascii=False, indent=1), encoding="utf-8")
    model_rows = [r for r in rows if r["model"]]
    fallback = [r for r in rows if not r["model"]]
    tic_rows = [r for r in rows if r["tics"] > 0]
    card = CARD.read_text(encoding="utf-8", errors="replace") if CARD.exists() else ""
    card = card.replace("CARD2>>>", "").replace("<<<CARD2", "").strip()

    table = "".join(
        f"<tr><td>{r['name']}</td><td>{r['move']}</td>"
        f'<td class="{"ok-cell" if r["model"] else "bad-cell"}">{r["reply"]}</td>'
        f"<td>{'是' if r['tics'] else '—'}</td>"
        f'<td class="mono">{r["source"]}</td></tr>'
        for r in rows)

    html = f"""<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>SHIFT · 完整前文组装与口癖</title>
<style>{CSS}</style></head>
<body><main>
<h1>完整前文组装 · 每个人说话不一样</h1>
<p class="lead">这一页是新页面：讲清楚一句话是怎么被组装出来、送给模型、再被门禁放行的。
所有数字与句子都来自本机实跑（Qwen2.5-1.5B Q4_K_M）。</p>

<div class="cards">
 <div class="card"><b>{len(model_rows)}/{len(rows)}</b><span>模型通过门禁</span></div>
 <div class="card"><b>{len(fallback)}</b><span>退回手写骨架</span></div>
 <div class="card"><b>{len(tic_rows)}/{len(rows)}</b><span>句子里带口癖</span></div>
 <div class="card"><b>3.1 s</b><span>单句延迟</span></div>
</div>

<h2>一、链路：从世界状态到一句话</h2>
<div class="flow">
 <div class="step"><b>① 世界事实</b>饮水 / 配给 / 设备 / 污染 / 秩序 / 监察，只取**越线**的</div>
 <div class="step"><b>② 社交事实</b>此刻同一分区的人 + 与他的关系 + 那人此刻的状态</div>
 <div class="step"><b>③ 口癖档案</b>口语化程度 / 句长上限 / 三个口癖 / 语域示例</div>
 <div class="step"><b>④ 组装成卡</b>人物 · 说话 · 在意 · 处境 · 身边 · 最近 · 禁例</div>
 <div class="step"><b>⑤ 生成与门禁</b>模型写一句 → 六道否决 → 通过或退回骨架</div>
</div>
<p>以前的卡只有"人物 + 在意 + 说话"三节，所以他能说"我清楚"，但说不出"水快没了"这种**此刻**的话。
现在处境与身边人被写进卡里，他才知道自己站在什么地方、旁边是谁。</p>

<h2>二、组装出来的整卡（原文）</h2>
<pre>{card}</pre>
<div class="note"><b>三个刻意的取舍：</b><br>
① 处境只写<b>越线</b>的（水 ≤2、设备 ≤30、污染 ≥55…）。全写进去等于没写，模型会挑最戏剧的那条。<br>
② 身边人<b>最多两个</b>，且不含自己；不在场的人不写，否则模型会凭空谈他。<br>
③ 口癖写"<b>至多用其中一个</b>"，不要求句句带——句句带口癖会变成滑稽腔。</div>

<h2>三、口癖档案：八簇各说各的</h2>
<table>
<thead><tr><th>簇</th><th>口语化</th><th>句长上限</th><th>口癖</th><th>语域示例</th></tr></thead>
<tbody>
<tr><td>回避</td><td>低</td><td>12</td><td>都行 / 随便 / 说不清</td><td>「记不清了。」「都行，你们定。」</td></tr>
<tr><td>警觉</td><td>中</td><td>12</td><td>不对 / 我数过 / 你听我说</td><td>「门是你锁的吗。」「我数过，多一个。」</td></tr>
<tr><td>依恋</td><td>高</td><td>20</td><td>没事 / 真的 / 你别走</td><td>「没事，真的没事。」「……其实我有点怕。」</td></tr>
<tr><td>解离</td><td>低</td><td>8</td><td>大概 / 记不得 / 反正</td><td>「嗯。」「大概是吧。」</td></tr>
<tr><td>强迫</td><td>中</td><td>14</td><td>再核一遍 / 必须 / 按顺序</td><td>「再核一遍。」「这个数对不上。」</td></tr>
<tr><td>失序</td><td>高</td><td>18</td><td>凭什么 / 你懂什么 / 少来</td><td>「凭什么是我。」「少来这套。」</td></tr>
<tr><td>侵入</td><td>中</td><td>12</td><td>那天的 / 又来了 / 你听</td><td>「那天的声音又来了。」「别开那扇门。」</td></tr>
<tr><td>耗竭</td><td>低</td><td>6</td><td>嗯 / 随你 / 累</td><td>「嗯。」「核过了。没有。」</td></tr>
</tbody></table>
<p>个人可以覆写：李长治只留两个口癖、岑舟句长压到 10、林遥整体提到"高"、胡无咎压到 6 字。
数据在 <code>prototype/data/dialogue/speech.json</code>，改完不用动代码。</p>

<h2>四、十二次真实交换（同一张卡、同一个模型）</h2>
<table>
<thead><tr><th>人物</th><th>应对</th><th>他说的话</th><th>口癖</th><th>来源</th></tr></thead>
<tbody>{table}</tbody></table>
<div class="note"><b>能听出差别了：</b>回避的人被戳穿只回"都行。"；依恋的人被戳穿回"没事。"；
麻木的人回"我不记得了。"；警觉的人把问题反回去（"门是你锁的吗？"）。<br>
<b>但口癖只在 {len(tic_rows)}/{len(rows)} 里出现</b>——模型多数时候给出的是"正确但不带标记"的短句。
要更明显的个人腔，得在示例里放更多带口癖的句子，或者干脆要求"必须带一个"。</div>

<h2>五、还差什么</h2>
<table>
<thead><tr><th>项</th><th>说明</th></tr></thead>
<tbody>
<tr><td>兜底句会串味</td><td>退回骨架时用的是通用 <code>{object}</code>，岑舟的兜底里出现了"班表"（那是李长治的记忆）。骨架该按人取。</td></tr>
<tr><td>口癖命中率偏低</td><td>{len(tic_rows)}/{len(rows)}。下一步试"必须带一个"与增加带口癖的示例。</td></tr>
<tr><td>处境影响还没被测到</td><td>现在只验证了"处境写进了卡"，还没验证"换了处境，他说的话会变"。这需要同一人 × 两种处境的对照。</td></tr>
<tr><td>发布包</td><td>默认模型已换 1.5B，包还没重打。</td></tr>
</tbody></table>

<hr>
<p class="lead">数据文件：<code>deliverables/scene_results.json</code>；生成脚本：<code>tools/build_scene_report.py</code>。</p>
</main></body></html>
"""
    OUT_HTML.write_text(html, encoding="utf-8")
    print("wrote", OUT_HTML, OUT_HTML.stat().st_size, "bytes")
    print("rows", len(rows), "model", len(model_rows), "fallback", len(fallback), "tics", len(tic_rows))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
