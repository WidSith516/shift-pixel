from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\psyche_panel.gd")
src = p.read_text(encoding="utf-8")
# 从中心向四周发散：起点角度用 -PI/2 但半径要够，且从圆心向外
src = src.replace(
"	# 递归绘制分形\n	_draw_branch(Vector2(cx, cy), radius, -PI * 0.5, depth, branches, frag, occl, base, 0)",
"	# 递归绘制分形：从圆心向四周发散\n	for i in range(branches):\n		var ang := TAU * float(i) / float(branches) - PI * 0.5\n		var jitter := (sin(float(i) * 11.3) * 0.5 + 0.5) * frag * 0.5\n		_draw_branch(Vector2(cx, cy), radius * 0.55, ang + jitter, depth, maxi(2, branches - 2), frag, occl, base, 0)")
p.write_text(src, encoding="utf-8")
print("radial fractal")
