import pathlib

p = pathlib.Path(r"D:\shift-pixel\docs\README.md")
s = p.read_text(encoding="utf-8")

old = "| 现在到底能玩什么、不能宣称什么 | [00-status/现状与保真反馈.md](00-status/现状与保真反馈.md) |"
new = (old + "\n"
       "| **逐屏批注 / 对齐改动** | [00-status/页面原型对齐讨论稿.md](00-status/页面原型对齐讨论稿.md) · 待确认清单 [待确认问题清单.json](00-status/待确认问题清单.json) |\n"
       "| 一次性截图评审页（单文件，可直接转发） | `deliverables/页面原型评审.html` |")
assert old in s
s = s.replace(old, new, 1)

s = s.replace(
    "├── 00-status/\n│   └── 现状与保真反馈.md           ← 必读：能玩/不能宣称",
    "├── 00-status/\n│   ├── 现状与保真反馈.md           ← 必读：能玩/不能宣称\n"
    "│   ├── 页面原型对齐讨论稿.md        ← 逐屏截图 + 问题 + 改法 + 待确认\n"
    "│   └── 待确认问题清单.json          ← 机器可读：已决 / 未决（含默认值）")

p.write_text(s, encoding="utf-8")
print("docs index updated")