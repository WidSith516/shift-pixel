from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\asset_library_probe.gd")
src = p.read_text(encoding="utf-8")
old = '''	var counts := {}'''
new = '''	# ── 建筑构件 ──
	var structures := [
		{"name": "door_frame", "parts": LIB.door_frame(1.0, 2.1, 0.12, 21, 0.45), "min": 12},
		{"name": "window_frame", "parts": LIB.window_frame(1.4, 1.2, 0.10, 22, 0.4), "min": 12},
		{"name": "stair_flight", "parts": LIB.stair_flight(8, 2.0, 0.18, 0.28, 23, 0.55), "min": 18},
		{"name": "ceiling_lamp", "parts": LIB.ceiling_lamp(24, 0.25), "min": 6},
		{"name": "pipe_run", "parts": LIB.pipe_run(2.4, 25, 0.4), "min": 12},
		{"name": "vent", "parts": LIB.vent(0.6, 0.35, 26), "min": 10},
	]
	for s in structures:
		var parts: Array = s.parts
		check(parts.size() >= int(s.min), "%s_blocks:%d>=%d" % [s.name, parts.size(), s.min])
		var degenerate := 0
		for pp in parts:
			var sz: Vector3 = pp.size
			if sz.x <= 0.0 or sz.y <= 0.0 or sz.z <= 0.0:
				degenerate += 1
			families[str(pp.family)] = true
		check(degenerate == 0, "%s_no_degenerate" % s.name)

	# ── 生活杂物（资源点视觉载体） ──
	var props := [
		{"name": "bucket", "parts": LIB.bucket(31, 0.5), "min": 8, "resource": "water"},
		{"name": "crate", "parts": LIB.crate(32, 0.45), "min": 12, "resource": "food/parts"},
		{"name": "laundry", "parts": LIB.laundry(33, 0.6), "min": 4, "resource": "cloth"},
		{"name": "paper_stack", "parts": LIB.paper_stack(34, 0.3), "min": 8, "resource": "records"},
		{"name": "toolbox", "parts": LIB.toolbox(35, 0.5), "min": 10, "resource": "tool"},
		{"name": "cup", "parts": LIB.cup(36, 0.4), "min": 5, "resource": "water"},
	]
	for pr in props:
		var parts2: Array = pr.parts
		check(parts2.size() >= int(pr.min), "%s_blocks:%d>=%d" % [pr.name, parts2.size(), pr.min])
		var degenerate2 := 0
		for pp in parts2:
			var sz2: Vector3 = pp.size
			if sz2.x <= 0.0 or sz2.y <= 0.0 or sz2.z <= 0.0:
				degenerate2 += 1
			families[str(pp.family)] = true
		check(degenerate2 == 0, "%s_no_degenerate" % pr.name)

	var counts := {}'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("probe extended")
else:
    print("ANCHOR NOT FOUND")
