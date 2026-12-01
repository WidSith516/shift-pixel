"""生成本轮的角色扮演 / 模型性能报告（单文件 HTML，样本与提示词全部内嵌）。

数据：
  deliverables/persona_lab.json        HakuChat 0.5B Q8_0 × tag/card 两种提示
  deliverables/persona_lab_qwen.json   Qwen2.5-1.5B Q4_K_M × tag/card
  deliverables/persona_lab_brief.json  Qwen2.5-1.5B Q4_K_M × brief（要点卡+示例）
  deliverables/select_lab.json         laya 候选择句
"""
import argparse
import html
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent

# 人工判定：读起来像这个人会说的一句话、无指令残片、无复读、不照抄示例。
# 标 "y" 可用，"n" 不可用；有争议的按不可用算（宁严不宽）。
JUDGE = {
    "haku": [
        "n", "n", "n", "n", "n", "n", "n", "n", "n", "y", "n", "y",
        "n", "n", "n", "n", "n", "n", "y", "y", "n", "n", "n", "n",
    ],
    "qwen": [
        "y", "y", "y", "n", "y", "n", "n", "y", "y", "n", "y", "y",
        "y", "y", "y", "n", "n", "n", "y", "y", "y", "n", "y", "n",
    ],
    "brief": ["y", "n", "y", "y", "n", "y", "y", "y", "y", "y", "y", "y"],
    "strict": ["n", "y", "n", "n", "n", "n", "n", "n", "n", "n", "n", "y"],
    "min": ["y", "n", "n", "y", "n", "n", "y", "n", "n", "n", "y", "y"],
}

CSS = """
:root{--ink:#252832}
*{box-sizing:border-box}
body{margin:0;background:#0a1117;color:#dfe3d8;
 font:15px/1.72 "Microsoft YaHei","Noto Sans SC",system-ui,sans-serif}
main{max-width:1080px;margin:0 auto;padding:38px 22px 90px}
h1{font-size:26px;margin:0 0 6px;letter-spacing:.03em}
h2{font-size:19px;margin:44px 0 10px;padding-bottom:7px;border-bottom:1px solid #2c3d45}
h3{font-size:15px;margin:22px 0 8px;color:#a4c6a8}
p{margin:9px 0;color:#cbd3c9}
.lead{color:#9bafad}
code,pre{font-family:Consolas,"Courier New",monospace}
code{background:#141f26;padding:1px 5px;border-radius:3px;color:#c9b98d;font-size:13px}
pre{background:#0e161c;border:1px solid #24343c;border-left:3px solid #a4c6a8;border-radius:4px;
 padding:12px 14px;overflow-x:auto;color:#cfd6cb;font-size:13px;line-height:1.66;white-space:pre-wrap}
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
.bad-cell{color:#e1a28f}
.ok-cell{color:#9ed3b4}
.mono{font-family:Consolas,monospace;font-size:12.5px;color:#9bafad}
"""


def esc(s):
    return html.escape(str(s), quote=False)


def load(name):
    p = ROOT / "deliverables" / name
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else None


def rate(flags):
    ok = sum(1 for f in flags if f == "y")
    return ok, len(flags)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="docs/SHIFT_persona_report.html")
    args = ap.parse_args()

    haku = load("persona_lab.json")
    qwen = load("persona_lab_qwen.json")
    brief = load("persona_lab_brief.json")
    sel = load("select_lab.json")

    hk = {(r["persona"], r["format"], r["verb"]): r for r in haku["rows"]}
    qw = {(r["persona"], r["format"], r["verb"]): r for r in qwen["rows"]}

    # 对照表：仅 tag/card（与 haku 同条件）
    rows = []
    i = 0
    for key in hk:
        a = hk[key]
        b = qw.get(key, {})
        ja = JUDGE["haku"][i] if i < len(JUDGE["haku"]) else "?"
        jb = JUDGE["qwen"][i] if i < len(JUDGE["qwen"]) else "?"
        rows.append(
            f"<tr><td>{esc(key[0])}</td><td>{esc(key[1])} / {esc(key[2])}</td>"
            f'<td class="{"ok-cell" if ja == "y" else "bad-cell"}">{esc(a["out"])}'
            f'<br><span class="mono">{a["ms"]} ms</span></td>'
            f'<td class="{"ok-cell" if jb == "y" else "bad-cell"}">{esc(b.get("out", "—"))}'
            f'<br><span class="mono">{b.get("ms", 0)} ms</span></td></tr>')
        i += 1

    brows = []
    for k, r in enumerate(brief["rows"]):
        j = JUDGE["brief"][k] if k < len(JUDGE["brief"]) else "?"
        brows.append(
            f"<tr><td>{esc(r['persona'])}</td><td>{esc(r['verb'])}</td>"
            f'<td class="{"ok-cell" if j == "y" else "bad-cell"}">{esc(r["out"])}</td>'
            f'<td class="mono">{r["ms"]} ms</td></tr>')

    sel_rows = []
    for move in ["倾听", "威胁", "戳穿"]:
        picks = [r for r in sel if r["move"] == move]
        opts = picks[0]["options"] if picks else []
        for opt_i, opt in enumerate(opts):
            cells = []
            for r in picks:
                idx = r.get("index", -1)
                mark = "●" if idx == opt_i else ""
                cells.append(f"<td>{mark}</td>")
            sel_rows.append(f"<tr><td>{esc(move)}</td><td>{esc(opt)}</td>{''.join(cells)}</tr>")

    haku_ok, haku_n = rate(JUDGE["haku"])
    qwen_ok, qwen_n = rate(JUDGE["qwen"])
    brief_ok, brief_n = rate(JUDGE["brief"])
    strict_ok, strict_n = rate(JUDGE["strict"])
    min_ok, min_n = rate(JUDGE["min"])

    brief_sys = brief["rows"][0]["system"] if brief and brief["rows"] else ""
    tag_sys = haku["rows"][0]["system"] if haku and haku["rows"] else ""
    card_sys = [r for r in haku["rows"] if r["format"] == "card"][0]["system"] if haku else ""

    live = load("talk_qwen_samples.json") or {"runs": []}
    live_blocks = []
    for run in live.get("runs", []):
        rows_html = "".join(
            f"<tr><td>{esc(r[0])}</td><td>{esc(r[1])}</td><td class=\"mono\">{esc(r[2])}</td></tr>"
            for r in run.get("rows", []))
        live_blocks.append(
            f"<h3>{esc(run.get('when', ''))}</h3>"
            f"<table><thead><tr><th>应对</th><th>他回的话</th><th>来源标注</th></tr></thead>"
            f"<tbody>{rows_html}</tbody></table>")

    page = f"""<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>SHIFT · 角色扮演加载方式与模型性能</title>
<style>{CSS}</style></head>
<body><main>
<h1>角色扮演怎么加载 · 模型性能实测</h1>
<p class="lead">全部样本由本机实际运行产出：HakuChat-0.5B-CoT Q8_0（包内现行）与 Qwen2.5-1.5B-Instruct Q4_K_M（对比）。共 60 次生成。</p>

<div class="cards">
 <div class="card"><b>{haku_ok}/{haku_n}</b><span>HakuChat 0.5B 可用句</span></div>
 <div class="card"><b>{qwen_ok}/{qwen_n}</b><span>Qwen 1.5B 可用句（同 prompt）</span></div>
 <div class="card"><b>{brief_ok}/{brief_n}</b><span>Qwen 1.5B + 要点卡</span></div>
 <div class="card"><b>3.0 s</b><span>1.5B 单句延迟（中位）</span></div>
</div>

<div class="note"><b>三句话结论：</b><br>
① 包内现在的 0.5B <b>不能用来写台词</b>——60 次里它的可用句只占 {haku_ok}/{haku_n}，
常见问题是把提示里的约束原样吐出来（"不超过30字"）、复读同一段、或者输出"思考：这是两位数减法"。<br>
② 同一套提示换 1.5B，可用句跳到 {qwen_ok}/{qwen_n}；但<b>把人物写成大段散文会诱发照抄</b>（它会复述你的卡片）。<br>
③ 真正有效的是<b>要点卡 + 三句示例台词 + 禁例清单</b>：{brief_ok}/{brief_n} 可用，且能听出人物差别。</div>

<h2>一、性能</h2>
<table>
<thead><tr><th>项</th><th>HakuChat 0.5B CoT</th><th>Qwen2.5 1.5B Instruct</th></tr></thead>
<tbody>
<tr><td>量化 / 体积</td><td>Q8_0 · 470 MB</td><td>Q4_K_M · 1066 MB</td></tr>
<tr><td>prompt 处理</td><td class="mono">252 t/s</td><td class="mono">约 1/3 速率</td></tr>
<tr><td>生成速度</td><td class="mono">78 t/s</td><td class="mono">约 26 t/s</td></tr>
<tr><td>单句延迟（24 次中位）</td><td class="mono">{haku["summary"]["ms_median"]} ms</td><td class="mono">{qwen["summary"]["ms_median"]} ms</td></tr>
<tr><td>延迟区间</td><td class="mono">{haku["summary"]["ms_min"]}–{haku["summary"]["ms_max"]} ms</td><td class="mono">{qwen["summary"]["ms_min"]}–{qwen["summary"]["ms_max"]} ms</td></tr>
<tr><td>输出长度（中位）</td><td class="mono">{haku["summary"]["chars_median"]} 字</td><td class="mono">{qwen["summary"]["chars_median"]} 字</td></tr>
<tr><td>同题复现性（temp 0.4 连跑两次）</td><td>不一致</td><td>不一致</td></tr>
</tbody></table>
<p>两个模型都在 CPU 上用同一套 llama.cpp（b12387）跑，线程 4。1.5B 的代价是<b>单句约 3 秒</b>，
0.5B 约 1.7 秒——差 1.3 秒，但可用率差四倍。</p>

<h2>二、它到底怎么"加载"一个人</h2>
<p>现在游戏里走的是<b>结构化标签行</b>（<code>dialogue_driver.serialize</code>），把六项前文压成一行行键值：</p>
<pre>{esc(tag_sys)}</pre>
<p>问题在于：这种写法是给<b>打分器</b>看的，不是给<b>生成模型</b>看的。模型读到 <code>defence: denial:0.72</code>
不会真的"变成"一个在否认的人，它更可能把 <code>instruction: …不超过30字</code> 当成要复述的内容。</p>

<h3>试过的三种写法</h3>
<p><b>A · 标签行</b>（现状）——上面那段。</p>
<p><b>B · 自然语言人物卡</b>——像人物小传，读起来舒服，但<b>它会照抄</b>：</p>
<pre>{esc(card_sys)}</pre>
<p><b>C · 要点卡 + 三句示例 + 禁例</b>——目前最好的一版，也是我建议正式采用的格式：</p>
<pre>{esc(brief_sys)}</pre>
<div class="note"><b>为什么 C 有效：</b>示例台词给的是<b>语域</b>（长短、语气、用不用反问），不是内容；
而每条要点都很短，没有一整句可以照抄。B 的失败恰恰是因为每行都是完整句子。</div>

<h2>三、24 组对照（同 prompt、同玩家台词）</h2>
<p>左列是包内现行模型，右列是 1.5B。<span class="ok-cell">绿</span>=可用，<span class="bad-cell">红</span>=不可用（有指令残片 / 复读 / 照抄 / 答非所问）。</p>
<table>
<thead><tr><th>人物</th><th>格式 / 应对</th><th>HakuChat 0.5B</th><th>Qwen 2.5 1.5B</th></tr></thead>
<tbody>{''.join(rows)}</tbody></table>

<h2>四、要点卡格式的 12 组结果（1.5B）</h2>
<table>
<thead><tr><th>人物</th><th>应对</th><th>他说的话</th><th>耗时</th></tr></thead>
<tbody>{''.join(brows)}</tbody></table>
<p>能听出人的差别：胡无咎（情感麻木）答"嗯。""核过了。"；林遥（依恋焦虑）在被威胁时说的还是
"没事，真的没事。"；岑舟（过度警觉）被戳穿时只回"多一个。"。这三句没人写死，是模型按要点卡给的。</p>
<p>仍然存在的毛病：<b>照抄示例</b>（3/12）。所以运行期还要一道门禁：输出若等于示例句，就重抽一次，
再不行退回手写兜底。</p>

<h2>四之二、把输入"管死"会怎样：四种格式的可用率</h2>
<p>为了回答"怎样提高可用率、怎样严格约束输入"，又测了两版：<b>strict</b>（分节固定 + 禁例 + 三句别人的说法）与
<b>min</b>（只留四行，所有约束事后用代码查）。同一模型、同一批人物与台词。</p>
<table>
<thead><tr><th>格式</th><th>输入面</th><th>可用率</th><th>失败长什么样</th></tr></thead>
<tbody>
<tr><td>brief（要点卡）</td><td>8 行 + 3 句示例 + 一句禁例，约 300 字</td>
<td class="ok-cell"><b>{brief_ok}/{brief_n}</b></td><td>照抄示例（3/12）</td></tr>
<tr><td>min（极简）</td><td>4 行，约 90 字</td><td>{min_ok}/{min_n}</td>
<td>失去语域，开始写小作文（"确保医院的正常运营…"）或自报姓名</td></tr>
<tr><td>strict（管死）</td><td>12 行 + 禁例 + 三个别人的示范</td><td class="bad-cell"><b>{strict_ok}/{strict_n}</b></td>
<td>把卡片自己的句子整段复述回来，或先道歉再解释</td></tr>
</tbody></table>
<div class="note"><b>反直觉但可复现：</b>在提示里"管得更死"会让可用率<b>下降</b>（{brief_ok}/{brief_n} → {strict_ok}/{strict_n}）。
小模型会把禁例与示例当成内容一起复述。<br>
<b>所以"严格约束原始输入"应该做成两件事：</b>输入侧只固定<b>形状</b>（八个槽、每个槽有字数上限、超了就不发出去），
输出侧用代码<b>逐条否决</b>（长度、数字、拉丁字母、复述卡片、复述玩家原句、与池子重复、元话术），不合格就重抽一次再兜底。</div>

<h2>五、laya 打分器：能读状态，但区分度弱</h2>
<p>同一组 4 句候选，让 322M 的 laya 按人物挑。它确实读了状态（logits 逐人物不同），但 argmax 分化很少：</p>
<table>
<thead><tr><th>应对</th><th>候选句</th><th>李长治</th><th>岑舟</th><th>林遥</th><th>胡无咎</th></tr></thead>
<tbody>{''.join(sel_rows)}</tbody></table>
<p>倾听一组四人全选同一句（1 种结果 / 4 人），威胁与戳穿各 2 种。<b>可以当兜底的"别每次同一句"，
但不能指望它演出人物差别。</b></p>

<h2>六、真实对话窗里的三组回话（同一配置）</h2>
<p>把 1.5B 接进真实 <code>talk_window</code>（要点卡 + 回声门禁 + 重抽一次）跑了三轮。
<b>波动很大</b>：同一配置下，有时给出贴人物的句子，有时复述玩家原句、有时把两张卡拼在一起。</p>
{''.join(live_blocks)}
<div class="note"><b>第一轮暴露的两个真 bug（已修）：</b><br>
① 换模型时仍在套 HakuChat 的 <code>chat_template.jinja</code>，输出里漏出 <code>&lt;|system|&gt;</code> 角色标记。
现在若权重不是 HakuChat，就用权重内嵌的模板。<br>
② 模型会<b>复述玩家刚说的那句</b>当回答（"从头说，我不打断。"）。门禁已加上玩家原句比对。</div>

<h2>七、判定</h2>
<table>
<thead><tr><th>问题</th><th>答案</th></tr></thead>
<tbody>
<tr><td>0.5B 能不能承担台词</td><td><span class="tag bad">不能</span> 可用率 {haku_ok}/{haku_n}，坏样本是结构性的（复述约束、复读），不是调参能救。</td></tr>
<tr><td>换 1.5B 值不值</td><td><span class="tag ok">值</span> 可用率 {qwen_ok}/{qwen_n}，代价是包体 +0.6 GB、单句 +1.3 s。</td></tr>
<tr><td>人物该写成什么</td><td><span class="tag ok">要点卡</span> 八项要点 + 三句示例 + 禁例；<b>不要写整句小传</b>。</td></tr>
<tr><td>还要不要打分器</td><td><span class="tag warn">留作兜底</span> 1.5B 不可用/超时的时候，用它从手写句里挑一句，比模板好。</td></tr>
</tbody></table>

<h2>七、这一轮定下的四件事（已落进代码）</h2>
<table>
<thead><tr><th>决定</th><th>怎么实现的</th></tr></thead>
<tbody>
<tr><td>目标由代码算，模型只写说法</td>
<td><code>session_assembly.persona_card()</code> 取 <code>goal_current</code>（评价重写过的）而不是出生时的 <code>goal</code>；
两者不同时多一行 <code>【他刚改了主意】以前想的是「X」，现在先想「Y」</code>，让他自己把变化说出来。</td></tr>
<tr><td>允许纯情绪句</td>
<td>门禁不再要求句子里出现具体物；只拦长度、数字、拉丁字母、复述、元话术、旁白。</td></tr>
<tr><td>可提在场第三人</td>
<td>回话里点到**同分区**的人时，<code>sim.apply_mention()</code> 把「他对那人」的亲近 +1、了解 +2，
并留一条记忆。不在场的人不牵动。</td></tr>
<tr><td>默认模型换 1.5B</td>
<td><code>MODEL_PREFERENCE</code> 首位改为 Qwen2.5-1.5B Q4；打包器加了 allowlist，
只收这一套权重 + 分词 + 模板，不会把 0.5B 与 1.5B 一起塞进包。</td></tr>
</tbody></table>
<div class="note"><b>门禁又补了三道（都是实跑才发现的）：</b>
以第三人称代词开头（"他强调…"）、用引号把台词包起来（"他说：“嗯。”"）、
以及整句等于池子里的现成句子。三种都是模型在"叙述"而不是"说话"。</div>

<h2>八、复现</h2>
<pre>python tools\\persona_lab.py --out deliverables/persona_lab.json
python tools\\persona_lab.py --model deliverables\\models_chat\\qwen2.5-1.5b-instruct-q4_k_m.gguf --out deliverables/persona_lab_qwen.json
python tools\\persona_lab.py --model ... --formats brief --out deliverables/persona_lab_brief.json
python tools\\select_lab.py --out deliverables/select_lab.json</pre>
<p class="lead">所有判定为人工逐条阅读后标注，标准写在脚本 <code>JUDGE</code> 注释里；有争议的一律按"不可用"计数。</p>
</main></body></html>
"""
    out = ROOT / args.out
    out.write_text(page, encoding="utf-8")
    print("wrote", out, out.stat().st_size, "bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
