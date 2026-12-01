import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
lines = p.read_text(encoding="utf-8").splitlines()

def find(pred, start=0):
    for i in range(start, len(lines)):
        if pred(lines[i]):
            return i
    return -1

# 1) 不再把引导条挂在 root_column（会吃掉 49px，把 3D 场景挤到 36%）
b = find(lambda l: " _build_guide_bar(root_column)" in l)
assert b > 0
del lines[b]

# 2) 改成挂进已有的 sys_strip（同一行，零额外高度，且全局可见）
s = find(lambda l: "sys_strip=HBoxContainer.new()" in l)
assert s > 0
lines.insert(s + 1, " _build_guide_bar(sys_strip)")

# 3) 引导条自身改成横向紧凑版（原来是 VBox 两行）
g = find(lambda l: l.startswith("func _build_guide_bar"))
assert g > 0
g_end = find(lambda l: l.startswith("func "), g + 1)
assert g_end > g

new_fn = '''func _build_guide_bar(parent:Node) -> void:
 # 引导条常驻在状态条这一行里。
 # 原因：它原来单独占一行（49px），把 3D 场景压到 36% 高度，
 # 而验收要求"场景是主区域"（>40%）。放进同一行既不遮场景，又保证切页签都看得见。
 guide_bar=PanelContainer.new()
 var bar_style:=_style(Color("25332d"),Color("698971"),4)
 bar_style.content_margin_top=2;bar_style.content_margin_bottom=2
 bar_style.content_margin_left=8;bar_style.content_margin_right=8
 guide_bar.add_theme_stylebox_override("panel",bar_style)
 parent.add_child(guide_bar)
 var row=HBoxContainer.new();row.add_theme_constant_override("separation",6)
 guide_bar.add_child(row)
 guide_bar_progress=_label("",11,C.accent);guide_bar_progress.custom_minimum_size.x=34;row.add_child(guide_bar_progress)
 guide_bar_title=_label("",12,C.text);guide_bar_title.custom_minimum_size.x=150;row.add_child(guide_bar_title)
 guide_bar_hint=_label("",11,C.muted);guide_bar_hint.custom_minimum_size.x=210
 guide_bar_hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;guide_bar_hint.clip_text=true
 row.add_child(guide_bar_hint)
 row.add_child(_button("跳过",func():guide.skip();_refresh_guide()))
 row.add_child(_button("重做",func():guide.restart();_refresh_guide()))
'''.splitlines()
lines[g:g_end] = new_fn
p.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("guide bar moved into sys strip; lines:", len(lines))