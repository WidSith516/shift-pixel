import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_panel.gd")
s = p.read_text(encoding="utf-8")

# 1) 引入分形视图
old = "const T = preload"
if old in s:
    s = s.replace(old, 'const FRACTAL = preload("res://psyche_fractal_view.gd")\nconst T = preload', 1)
else:
    # 文件里没有 T 常量时，挂到第一个 const 之前
    idx = s.index("const ")
    s = s[:idx] + 'const FRACTAL = preload("res://psyche_fractal_view.gd")\n' + s[idx:]

# 2) 左栏换成 shader 视图
old2 = '''	_graph_holder = Control.new()
	_graph_holder.custom_minimum_size = Vector2(320, 380)
	_graph_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph_holder.draw.connect(_draw_fractal)
	left.add_child(_graph_holder)'''
new2 = '''	# 分形视图：shader 驱动（之前是 _draw 递归画线，没有可调规则）
	_graph_holder = FRACTAL.new()
	_graph_holder.custom_minimum_size = Vector2(320, 380)
	_graph_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_graph_holder)'''
assert old2 in s
s = s.replace(old2, new2, 1)

p.write_text(s, encoding="utf-8")
print("psyche_panel: fractal view wired")

# 3) _refresh 里把数据推给 shader（找到 _draw_fractal 的调用点/刷新处）
s = p.read_text(encoding="utf-8")
print("refresh has fractal call:", "_draw_fractal()" in s or "queue_redraw" in s)