"""Create v1.1 graphical report from actual extracted v1.1 captures."""
from pathlib import Path
import base64, html, json
base=Path(r"D:\shift-pixel\deliverables")
shots=base/"v1.1_graphical_smoke"
manifest=json.loads((shots/"capture_manifest.json").read_text(encoding="utf-8"))
summary=json.loads(manifest["acceptance"].removeprefix("ACCEPT_V3_JSON "))
assert manifest["exit"]==0 and summary.get("check_count")==40 and not summary.get("failures")
def image(name):return "data:image/png;base64,"+base64.b64encode((shots/name).read_bytes()).decode("ascii")
cards=[("v3_overview.png","规划现场","v1.1 实际解包 Windows 场景。"),("v3_dispatch.png","排班与权限","真实岗位、领取路线与权限面板。"),("v3_active.png","行动执行","固定步执行中的现场状态。"),("v3_ending.png","九段终局","严格验收后的终局复核。")]
blocks="".join(f'<figure><img src="{image(n)}"><figcaption><b>{html.escape(t)}</b><br>{html.escape(d)}</figcaption></figure>' for n,t,d in cards)
page=f'''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>SHIFT v1.1 实机与双模型验收</title><style>body{{margin:0;background:#0b151a;color:#e7eee8;font:16px/1.6 "Microsoft YaHei",sans-serif}}main{{max-width:1160px;margin:auto;padding:42px 22px}}h1{{font-size:clamp(34px,5vw,62px);line-height:1.1}}h2{{margin-top:40px}}p,figcaption{{color:#adbfbb}}.k{{color:#e0b87a;font-size:12px;letter-spacing:.15em}}.top{{display:grid;grid-template-columns:repeat(4,1fr);gap:10px}}.card{{background:#15262d;border:1px solid #385159;padding:18px}}.card b{{display:block;font-size:25px;color:#a9d7b4}}.grid{{display:grid;grid-template-columns:1fr 1fr;gap:14px}}figure{{margin:0;background:#13232a;border:1px solid #385159}}img{{width:100%;display:block}}figcaption{{padding:14px}}.note{{border-left:3px solid #e0b87a;padding:12px 18px;background:#1a3034}}@media(max-width:760px){{.top,.grid{{grid-template-columns:1fr}}}}</style><main><div class="k">SHIFT / WINDOWS RELEASE · v1.1</div><h1>实际解包运行，<br>把结果留在画面里。</h1><p>截图来自 v1.1 完整总包解包后的 Windows 可执行文件；严格图形烟测与双模型主流程均来自实际运行。</p><div class="top"><div class="card"><b>40/40</b>严格图形九段与存档</div><div class="card"><b>7/7</b>解包双模型、对话、事件、交接</div><div class="card"><b>Vulkan0</b>Qwen GPU 尝试未回退</div><div class="card"><b>CPU</b>Laya ONNX 执行提供者</div></div><h2>实际游戏窗口</h2><div class="grid">{blocks}</div><h2>证据边界</h2><div class="note">图形截图是单次自动化运行，不替代人工多 Seed 试玩。Laya 只对规则合法候选排序；故障样例改派由规则执行。Qwen 文本是带来源的生成表述，需要核对原始回执。系统用户目录不可写时已验证回退到可执行文件旁 shift-data，界面显示实际路径。</div></main>'''
out=base/"SHIFT_v1.1_实机与双模型验收.html";out.write_text(page,encoding="utf-8");print(out)
