import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
lines = p.read_text(encoding="utf-8").splitlines()


def find(pred, start=0):
    for i in range(start, len(lines)):
        if pred(lines[i]):
            return i
    return -1


# 1) 常量：挂在 GUIDE 那行之后（本文件风格是 const X=preload 无空格）
g = find(lambda l: l.startswith('const GUIDE=preload'))
assert g > 0, "GUIDE const not found"
lines.insert(g + 1, 'const DOCK=preload("res://data_dock.gd")')

# 2) 成员变量：挂在 guide_frame 之后
m = find(lambda l: l.startswith("var guide_frame:PanelContainer"))
assert m > 0, "guide_frame not found"
lines[m + 1:m + 1] = [
    "var data_dock: Control",
    "var _dock_rooms: Array = []",
]

# 3) middle 里挂右栏
t = find(lambda l: l.startswith(" _build_events_tab(tabs)"))
assert t > 0, "events tab call not found"
lines.insert(t + 1, " _build_data_dock(middle)")

p.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("anchors patched, lines:", len(lines))