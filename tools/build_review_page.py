"""生成一页式截图评审表（自包含 HTML，图片内嵌 base64，可直接发给别人）。

为什么还要 HTML：Markdown 里的相对路径截图，换台机器或换个阅读器就断；
这一份是单文件，双击就能看，且每屏都带「现在什么状态 / 我打算怎么改 / 待你确认」。
"""
from __future__ import annotations

import base64
import json
import pathlib
import html

ROOT = pathlib.Path(r"D:\shift-pixel")
OUT = ROOT / "deliverables" / "页面原型评审.html"

SECTIONS = [
    ("entry", "入局链", [
        ("title", "标题页", "左标题 / 右三张剧本卡；选中后下方出详情",
         "剧本差异只体现在数字上，看不出会难在哪",
         "剧本卡改「难度条 + 三个具体差异」；选中后出对比图", "剧本是否标注预期时长？"),
        ("title_selected", "标题页 · 选中剧本", "选中后展开剧本详情",
         "详情是纯文字，偏长", "详情压到三行 + 一张对比图", "是否需要「继续上次存档」？"),
        ("creator_default", "捏人页", "左名单 / 中 3D 预览 / 右自述边界恐惧",
         "预览视口偏小；8 人剪影差别不够", "相机改 3/4 侧前方；每人一个主色", "角色是否保持完全去脸化？"),
        ("preview_viewport", "角色预览视口", "体素角色单独渲染",
         "体型差异在正视角下看不出来", "低机位 + 侧前方，肩宽/腿长才可见", "身高差要不要拉开？"),
        ("creator_third", "捏人页 · 第三个人", "切换名单后预览与详情同步",
         "切换后没有「和前一个人对比」", "加对比小图", "要不要对比视图？"),
        ("creator_rerolled", "捏人页 · 换外观后", "重掷外观后即时更新",
         "重掷只改发型与微调，观感变化小", "重掷时同时换衣物主色", "重掷是否允许改体型？"),
    ]),
    ("tabs", "主界面四页", [
        ("tab_0_场景", "场景页", "房间下拉 + 3D 场景 + 事件带 + 8 张人物卡 + 右侧人物栏",
         "顶部 8 个按钮无主次；右侧栏把场景压窄", "按钮砍到 4 个；人物栏改可收起抽屉", "人物栏默认收起还是展开？"),
        ("tab_1_人物", "人物页", "姓名/活动/疲劳 + 自述 + 任务与方式下拉 + 5 个按钮",
         "最像表单的一屏：下拉 + 竖排按钮，没有游戏感", "任务改图标宫格，方式改四段按钮", "任务图标要我画，还是先文字+色块？"),
        ("tab_2_事件", "事件页（玩法核心）", "左：同时 3–4 件事；右：说法 + 5 个应对 + 自由输入",
         "只有一屏；没把「你没处理的那几件」摆出来对比", "并发提到 4–5；处理完立刻显示其余恶化", "恶化幅度：温和 +3% 还是明显 +8%？"),
        ("tab_3_报告", "报告页", "左列报告条目 / 右侧 BBcode 详情",
         "条目看不出说的是谁，也无法两两对照", "条目加色点 + 摘要；支持选两条对照", "对照放本页还是单独一页？"),
    ]),
    ("demo", "七个面板（弹窗）", [
        ("panel_collection", "采集", "选人 → 选房间 → 选物品 → 容量预览 → 执行",
         "三列下拉堆叠", "改地图点选 + 右侧容量预览", "采集是否接受地图点选？"),
        ("panel_inventory", "库存", "登记 vs 实际并排，差异高亮",
         "表格感强", "改双列条形对比", "差异是否要标「谁经手」？"),
        ("panel_external", "外部区域", "地图绘制 + 区域切换 + 出发",
         "地图小、字多", "地图放大到 60% 宽", "外部是否要单独一页？"),
        ("panel_psyche", "精神分析", "递归分形 + 行为列表 + 对话列",
         "「对话」列是空的", "删空列；分形放大", "对话列要接模型，还是先删？"),
        ("panel_cooperation", "协作", "8 人 × 防御 × 应对策略",
         "列表 + 数值，看不出谁卡谁", "加阻碍点连线图", "连线图要不要做？"),
        ("panel_schedule", "排班预览", "技能/匹配分/权重拆解",
         "长文本", "改权重条形", "是否需要导出？"),
        ("feedback_shortage", "短缺脉冲", "全屏轻微脉冲 + 提示条",
         "脉冲幅度小，容易错过", "加大到可见但不刺眼", "脉冲要不要配声音（现在无音频）？"),
        ("page_0_场景", "场景页（对照）", "与 tabs 同图，用于对比",
         "—", "—", ""),
        ("page_1_人物", "人物页（对照）", "与 tabs 同图", "—", "—", ""),
        ("page_2_事件", "事件页（对照）", "与 tabs 同图", "—", "—", ""),
        ("page_3_报告", "报告页（对照）", "与 tabs 同图", "—", "—", ""),
    ]),
    ("main", "终局", [
        ("report_pair", "报告对照", "两种说法并排",
         "并排但不标「哪里冲突」", "冲突点加标记", "冲突是否要给玩家判定？"),
        ("ending_attributed", "终局三栏", "档案结论 / 在场者版本 / 值班记录",
         "文字量大；没有「你当时做错了什么」的复盘", "加关键节点回放；三段默认只显示首句",
         "复盘是否允许反事实提示？"),
    ]),
    ("avatars", "角色体素（8 人）", []),
]

AVATAR_NOTES = {
    "avatar_01": "Roman Tkachenko", "avatar_02": "龙丽珍", "avatar_03": "许遥",
    "avatar_04": "袁文熙", "avatar_05": "沈之昂", "avatar_06": "何冠",
    "avatar_07": "Thierry Lopez", "avatar_08": "袁未然",
}

CSS = """
:root{--bg:#0b141a;--panel:#15222b;--line:#3b565d;--text:#e1e3d6;--muted:#9bafad;--accent:#a4c6a8;--amber:#d9b983}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--text);font-family:"Microsoft YaHei UI","Microsoft YaHei",system-ui,sans-serif;font-size:15px;line-height:1.7}
header{padding:28px 32px 18px;border-bottom:1px solid var(--line)}
h1{margin:0 0 6px;font-size:26px;color:var(--accent);letter-spacing:1px}
.sub{color:var(--muted);font-size:13px}
nav{position:sticky;top:0;background:#0e1a20ee;backdrop-filter:blur(6px);padding:10px 32px;border-bottom:1px solid var(--line);z-index:9}
nav a{color:var(--text);margin-right:18px;text-decoration:none;font-size:13px;border-bottom:1px solid transparent}
nav a:hover{color:var(--accent);border-bottom-color:var(--accent)}
section{padding:26px 32px 8px}
h2{font-size:19px;color:var(--amber);border-left:3px solid var(--amber);padding-left:10px;margin:0 0 16px}
.cards{display:grid;grid-template-columns:repeat(auto-fill,minmax(520px,1fr));gap:18px}
.card{background:var(--panel);border:1px solid var(--line);border-radius:6px;overflow:hidden}
.card img{display:block;width:100%;height:auto;background:#000}
.body{padding:12px 14px}
.name{font-size:15px;color:var(--accent);margin-bottom:6px}
.row{display:grid;grid-template-columns:74px 1fr;gap:8px;font-size:13.5px;margin:5px 0}
.k{color:var(--muted)}
.q{color:var(--amber)}
.avatars{display:grid;grid-template-columns:repeat(auto-fill,minmax(180px,1fr));gap:12px}
.avatars figure{margin:0;background:var(--panel);border:1px solid var(--line);border-radius:6px;overflow:hidden}
.avatars figcaption{padding:6px 8px;font-size:12.5px;color:var(--muted)}
.note{margin:0 0 14px;color:var(--muted);font-size:13px}
footer{padding:24px 32px 40px;color:var(--muted);font-size:12.5px;border-top:1px solid var(--line);margin-top:18px}
"""


def img_tag(path: pathlib.Path) -> str:
    raw = path.read_bytes()
    b64 = base64.b64encode(raw).decode("ascii")
    return f'<img alt="{html.escape(path.stem)}" src="data:image/png;base64,{b64}">'


def main() -> int:
    manifest = json.loads((ROOT / "deliverables" / "screenshots_v0.4" / "manifest.json")
                          .read_text(encoding="utf-8"))
    files = {f"{f['group']}/{f['key']}": f for f in manifest["files"]}

    # 截图文件名里有中文，manifest 的 key 即文件名去掉 .png
    def find(group: str, key: str) -> pathlib.Path | None:
        d = ROOT / "deliverables" / "screenshots_v0.4" / group
        for p in d.glob("*.png"):
            if p.stem == key:
                return p
        # 兜底：manifest 里按 key 前缀找
        for k, f in files.items():
            if k.startswith(f"{group}/{key}"):
                cand = ROOT / f["file"]
                if cand.exists():
                    return cand
        return None

    parts = [
        "<!doctype html><html lang='zh-CN'><head><meta charset='utf-8'>",
        "<meta name='viewport' content='width=device-width,initial-scale=1'>",
        "<title>SHIFT · 页面原型评审</title>",
        f"<style>{CSS}</style></head><body>",
        "<header><h1>SHIFT · 页面原型评审</h1>",
        "<div class='sub'>全部截图来自当前构建实拍（Godot 1600×1000 / OpenGL Compatibility）·"
        f" 生成于 {html.escape(manifest.get('generated_by', ''))} · 共 "
        f"{len(manifest['files'])} 张</div></header>",
    ]
    nav = ["<nav>"]
    for key, title, _items in SECTIONS:
        nav.append(f"<a href='#{key}'>{html.escape(title)}</a>")
    nav.append("</nav>")
    parts += nav

    missing = []
    for key, title, items in SECTIONS:
        parts.append(f"<section id='{key}'><h2>{html.escape(title)}</h2>")
        if key == "avatars":
            parts.append("<p class='note'>每人 826 个表面体素格（0.06 m），身高 1.65 m，"
                         "8 人包围盒签名 8/8 不同。问题：色数仅 330–460，"
                         "剪影靠发型区分、体型差看不出来。</p>")
            parts.append("<div class='avatars'>")
            for k in sorted(AVATAR_NOTES):
                p = find("avatars", k)
                if p is None:
                    missing.append(f"avatars/{k}")
                    continue
                parts.append("<figure>" + img_tag(p) +
                             f"<figcaption>{html.escape(k)} · {html.escape(AVATAR_NOTES[k])}</figcaption></figure>")
            parts.append("</div></section>")
            continue

        parts.append("<div class='cards'>")
        for k, name, now, problem, plan, ask in items:
            p = find(key, k)
            if p is None:
                missing.append(f"{key}/{k}")
                continue
            parts.append("<div class='card'>" + img_tag(p) + "<div class='body'>")
            parts.append(f"<div class='name'>{html.escape(name)}</div>")
            parts.append(f"<div class='row'><span class='k'>现在</span><span>{html.escape(now)}</span></div>")
            if problem != "—":
                parts.append(f"<div class='row'><span class='k'>问题</span><span>{html.escape(problem)}</span></div>")
                parts.append(f"<div class='row'><span class='k'>打算改</span><span>{html.escape(plan)}</span></div>")
            if ask:
                parts.append(f"<div class='row'><span class='k q'>待你确认</span>"
                             f"<span class='q'>{html.escape(ask)}</span></div>")
            parts.append("</div></div>")
        parts.append("</div></section>")

    parts.append("<footer>缺失截图：" + (html.escape(", ".join(missing)) if missing else "无")
                 + "<br>复现：<code>python tools\\capture_all.py</code>　"
                   "清单：<code>deliverables/screenshots_v0.4/manifest.json</code></footer>")
    parts.append("</body></html>")

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("\n".join(parts), encoding="utf-8")
    print(f"wrote {OUT} ({OUT.stat().st_size} bytes) missing={missing}")
    return 0 if not missing else 1


if __name__ == "__main__":
    raise SystemExit(main())