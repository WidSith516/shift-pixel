import sys, json
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import shell, OUT
ICONS = [
 '<svg viewBox="0 0 24 24"><path d="M12 3 L20 7 V13 C20 17 16 20 12 21 C8 20 4 17 4 13 V7 Z"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="8" r="4"/><path d="M4 21 C4 16 8 14 12 14 C16 14 20 16 20 21"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M3 12 H21"/><path d="M7 8 V16"/><path d="M17 8 V16"/></svg>',
 '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="7" height="7"/><rect x="14" y="3" width="7" height="7"/><rect x="3" y="14" width="7" height="7"/><rect x="14" y="14" width="7" height="7"/></svg>',
 '<svg viewBox="0 0 24 24"><path d="M4 20 V10"/><path d="M10 20 V4"/><path d="M16 20 V13"/><path d="M22 20 V7"/></svg>',
 '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="M12 3 V21 M3 12 H21"/></svg>',
]
TITLES = ["防御总览","作用对象","参数","18 种","行为谱","可见层"]

# 复用原有 screens 内容
src = open(r"D:\shift-pixel\tools\_defense_page.py", encoding="utf-8").read()
# 提取 screens 列表构建部分：直接重新执行原脚本逻辑太复杂，改为读取已生成文件并替换
old_html = open(r"D:\shift-pixel\deliverables\design2\defenses.html", encoding="utf-8").read()
# 移除错误的注入行
import re
old_html = re.sub(r'\nSCREEN_ICONS = \[.*?\];\nSCREEN_TITLES = \[.*?\];\n', '\n', old_html, flags=re.S)
# 在 <script> 后插入正确的变量
inject = "<script>\nwindow.__ICONS__ = " + json.dumps(ICONS, ensure_ascii=False) + ";\nwindow.__TITLES__ = " + json.dumps(TITLES, ensure_ascii=False) + ";\n"
old_html = old_html.replace("<script>\nconst SCREEN_ICONS", inject + "const SCREEN_ICONS", 1)
# 上一行不匹配时直接替换第一个 <script>
if "window.__ICONS__" not in old_html:
    old_html = old_html.replace("<script>", inject, 1)
open(r"D:\shift-pixel\deliverables\design2\defenses.html","w",encoding="utf-8").write(old_html)
print("rewritten", len(old_html))
