from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\psyche_panel.gd")
src = p.read_text(encoding="utf-8")
start = src.find("func _draw_fractal() -> void:")
end = src.find("func _render_observation(")
if start < 0 or end < 0:
    print("ANCHOR NOT FOUND")
else:
    new_fn = '''func _draw_fractal() -> void:
	if residents.is_empty():
		return
	var g: Dictionary = _current_to_graph()
	var vp: Dictionary = PG.visual_params(g)
	var w := _graph_holder.size.x
	var h := _graph_holder.size.y
	var cx := w * 0.5
	var cy := h * 0.5
	var base := Color(str(vp.base_color))
	var branches := int(vp.branch_count)
	var depth := int(vp.recursion_depth)
	var frag := float(vp.fragmentation)
	var occl := float(vp.occlusion)
	var radius := minf(w, h) * 0.42

	# 背景网格（体素感）
	var grid := 18.0
	var gx := 0.0
	while gx < w:
		_graph_holder.draw_line(Vector2(gx, 0), Vector2(gx, h), Color(1, 1, 1, 0.018), 1.0)
		gx += grid
	var gy := 0.0
	while gy < h:
		_graph_holder.draw_line(Vector2(0, gy), Vector2(w, gy), Color(1, 1, 1, 0.018), 1.0)
		gy += grid

	# 递归绘制分形
	_draw_branch(Vector2(cx, cy), radius, -PI * 0.5, depth, branches, frag, occl, base, 0)

	# 核心：被遮蔽的部分
	var core_r := radius * (0.22 - occl * 0.10)
	_graph_holder.draw_circle(Vector2(cx, cy), core_r, base * Color(1, 1, 1, 1.0 - occl * 0.55))
	_graph_holder.draw_arc(Vector2(cx, cy), core_r + 1.0, 0, TAU, 48, base * Color(1, 1, 1, 0.9), 1.5)

func _draw_branch(origin: Vector2, length: float, angle: float, depth: int, branches: int,
		frag: float, occl: float, base: Color, level: int) -> void:
	if depth <= 0 or length < 5.0:
		return
	var end := origin + Vector2(cos(angle), sin(angle)) * length
	# 主干
	_graph_holder.draw_line(origin, end, base * Color(1, 1, 1, maxf(0.12, 0.75 - float(level) * 0.16)), maxf(1.0, 3.0 - float(level) * 0.6))
	# 体素块：沿主干放置
	var steps := maxi(2, 5 - level)
	for s in range(steps):
		var t := (float(s) + 1.0) / float(steps + 1)
		var pos := origin.lerp(end, t)
		var box := maxf(2.0, length * 0.075 * (1.0 - frag * 0.35))
		# 破碎：位置抖动
		var jx := (sin(float(s) * 12.9 + float(level) * 7.7) * 0.5 + 0.5) * frag * box * 1.8
		var jy := (cos(float(s) * 8.3 + float(level) * 5.1) * 0.5 + 0.5) * frag * box * 1.8
		pos += Vector2(jx - frag * box * 0.9, jy - frag * box * 0.9)
		var op := maxf(0.10, 0.90 - float(level) * 0.15 - occl * 0.35)
		_graph_holder.draw_rect(Rect2(pos.x - box * 0.5, pos.y - box * 0.5, box, box), base * Color(1, 1, 1, op))
	# 分叉
	if depth > 1:
		var n := branches if level == 0 else maxi(2, branches - level)
		var spread := PI * 0.55
		for i in range(n):
			var t := 0.0 if n == 1 else (float(i) / float(n - 1)) - 0.5
			var child_angle := angle + t * spread
			# 破碎：角度抖动
			child_angle += (sin(float(i) * 17.1 + float(level) * 9.3) * 0.5) * frag * 0.6
			var child_len := length * (0.62 + (sin(float(i) * 3.7) * 0.5 + 0.5) * 0.14)
			_draw_branch(end, child_len, child_angle, depth - 1, branches, frag, occl, base, level + 1)

'''
    src = src[:start] + new_fn + src[end:]
    p.write_text(src, encoding="utf-8")
    print("fractal draw rewritten")
