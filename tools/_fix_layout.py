from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\psyche_panel.gd")
src = p.read_text(encoding="utf-8")
old = '''	_graph_holder = Control.new()
	_graph_holder.custom_minimum_size = Vector2(320, 320)'''
new = '''	_graph_holder = Control.new()
	_graph_holder.custom_minimum_size = Vector2(320, 380)
	_graph_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("layout fixed")
else:
    print("NOT FOUND")
