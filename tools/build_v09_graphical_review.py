"""Create a self-contained graphical review using actual extracted v0.9 captures."""
from pathlib import Path
import base64
import html
import json

base = Path(r"D:\shift-pixel\deliverables")
shots = base / "v0.9_graphical_smoke"
manifest = json.loads((shots / "capture_manifest.json").read_text(encoding="utf-8"))
summary_text = manifest["acceptance"].removeprefix("ACCEPT_V3_JSON ")
summary = json.loads(summary_text)
if manifest["exit"] != 0 or summary.get("failures") or summary.get("check_count") != 40:
    raise SystemExit("graphical acceptance has not passed 40 checks")


def image(filename):
    path = shots / filename
    data = base64.b64encode(path.read_bytes()).decode("ascii")
    return f"data:image/png;base64,{data}"

cards = [("v3_overview.png", "规划现场", "引导遮罩开启时的实际解包游戏场景；当前截图对应单次随机 Seed。"),
         ("v3_dispatch.png", "排班与权限", "通过真实界面选择领取路线、岗位和安排方式。"),
         ("v3_active.png", "行动执行", "实际固定步执行中的现场状态与时间条。"),
         ("v3_ending.png", "九段终局", "烟测走完九段后打开的终局复核。")]
blocks = "".join(f'<figure><img src="{image(file)}" alt="{html.escape(title)}"><figcaption><b>{html.escape(title)}</b><br>{html.escape(desc)}</figcaption></figure>' for file, title, desc in cards)
page = f'''<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>SHIFT v0.9 实机与双模型验收</title><style>body{{margin:0;background:#0b151a;color:#e7eee8;font:16px/1.6 "Microsoft YaHei",sans-serif}}main{{max-width:1160px;margin:auto;padding:42px 22px}}h1{{font-size:clamp(34px,5vw,62px);line-height:1.1;margin:10px 0}}h2{{margin-top:40px}}p,figcaption{{color:#adbfbb}}.k{{color:#e0b87a;font-size:12px;letter-spacing:.15em}}.top{{display:grid;grid-template-columns:repeat(4,1fr);gap:10px}}.card{{background:#15262d;border:1px solid #385159;padding:18px}}.card b{{display:block;font-size:25px;color:#a9d7b4}}.grid{{display:grid;grid-template-columns:1fr 1fr;gap:14px}}figure{{margin:0;background:#13232a;border:1px solid #385159}}img{{width:100%;display:block}}figcaption{{padding:14px}}figcaption b{{color:#e7eee8}}.note{{border-left:3px solid #e0b87a;padding:12px 18px;background:#1a3034}}@media(max-width:760px){{.top,.grid{{grid-template-columns:1fr}}}}</style></head><body><main><div class="k">SHIFT / WINDOWS RELEASE · v0.9</div><h1>实际解包运行，<br>把结果留在画面里。</h1><p>以下截图来自 v0.9 ZIP 解包后的 Windows 可执行文件，由图形烟测在同一实际运行中采集。模型建议、文本生成和规则故障样例的验证范围分别标注。</p><div class="top"><div class="card"><b>40/40</b>图形九段与隔离存档检查</div><div class="card"><b>7/7</b>解包双模型与便携存档烟测</div><div class="card"><b>Vulkan0</b>Qwen GPU 请求未回退</div><div class="card"><b>CPU</b>Laya ONNX 执行提供者</div></div><h2>实际游戏窗口</h2><div class="grid">{blocks}</div><h2>证据边界</h2><div class="note">图形截图为自动化烟测的单次运行，不代替人工试玩或多 Seed 验收。Laya 只在玩家为选中居民主动请求时参与合法候选排序；故障样例中的改派由规则驱动。Qwen 的对话、事件和交接文本是生成表述，需核对原始记录。</div><p>系统用户目录在本次环境中不可写：程序在用户目录不存在或不可写且没有同名存档时，回退到可执行文件旁的 shift-data；界面显示实际路径，两处都不可写时明确报错。日志和根证书相关标准错误仍需按环境排查。</p></main></body></html>'''
(base / "SHIFT_v0.9_实机与双模型验收.html").write_text(page, encoding="utf-8")
print("HTML_CREATED", base / "SHIFT_v0.9_实机与双模型验收.html")
