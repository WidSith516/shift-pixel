"""Embed the matted icons as base64 in a GDScript module.

Godot's import pipeline is blocked on this machine (mono/metadata write denied),
so `res://assets/icons/*.png` never gets an `.import` and load() returns null.
Embedding the bytes and building ImageTexture at runtime bypasses the pipeline
entirely and works identically in the editor run and in the exported build.
"""
import base64
import io
import os

KEYS = ["food", "water", "parts", "filter", "tools", "tp"]
SRC = os.path.join("deliverables", "icons_poster")
STICKER_DIR = os.path.join("deliverables", "stickers")
COLLECT_DIR = os.path.join("deliverables", "icons_collect_poster")
MOVE_DIR = os.path.join("deliverables", "move_icons")
OUT = os.path.join("prototype", "icon_data.gd")

lines = [
    "extends RefCounted",
    "## 自动生成：UI 资源图标（生图 -> 白底抠图 -> 平面招贴化 -> 128px -> base64 内嵌）。",
    "## 不走 Godot 导入管线，运行时用 Image.load_png_from_buffer 建纹理，",
    "## 开发运行与导出包都能拿到同一套图标。",
    "const DATA := {",
]
total = 0
for k in KEYS:
    p = os.path.join(SRC, k + ".png")
    b = io.open(p, "rb").read()
    total += len(b)
    lines.append('\t"%s": "%s",' % (k, base64.b64encode(b).decode("ascii")))
lines.append("}")
lines.append("")
lines.append("## 玩家手段的方形主题图标（平面设计）")
lines.append("const MOVES := {")
for kind in ("gentle", "forceful", "deceive", "defense", "probe"):
    p = os.path.join(MOVE_DIR, "mv_%s.png" % kind)
    b = io.open(p, "rb").read()
    lines.append('\t"%s": "%s",' % (kind, base64.b64encode(b).decode("ascii")))
lines.append("}")
lines.append("")
lines.append("## 收集品图标（16 件，生图 -> 白底抠图 -> 招贴化）")
lines.append("const COLLECT := {")
for cid in sorted(os.listdir(COLLECT_DIR)):
    if not cid.endswith(".png"):
        continue
    b = io.open(os.path.join(COLLECT_DIR, cid), "rb").read()
    lines.append('\t"%s": "%s",' % (cid[:-4], base64.b64encode(b).decode("ascii")))
lines.append("}")
lines.append("")
lines.append("## 事件类型图标（白色线稿，叠在等级形状里）")
lines.append("const TYPES := {")
for kind in ("seize", "misread", "avoid", "boundary", "selfharm", "conflict"):
    p = os.path.join(STICKER_DIR, "t_%s.png" % kind)
    b = io.open(p, "rb").read()
    lines.append('\t"%s": "%s",' % (kind, base64.b64encode(b).decode("ascii")))
lines.append("}")
lines.append("")
lines.append("## 危害等级贴纸：程序绘制的四形状（形状优先于颜色）")
lines.append("const STICKERS := {")
for lvl in (1, 2, 3, 4):
    p = os.path.join(STICKER_DIR, "sev%d.png" % lvl)
    b = io.open(p, "rb").read()
    lines.append('\t"%d": "%s",' % (lvl, base64.b64encode(b).decode("ascii")))
lines.append("}")

io.open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
print("wrote", OUT, "raw", total // 1024, "KB ->",
      os.path.getsize(OUT) // 1024, "KB source")
