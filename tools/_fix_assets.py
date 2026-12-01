from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\voxel_asset_library.gd")
src = p.read_text(encoding="utf-8")

# 1) shelf 背板高度超出：把背板高度限制在 height-0.30 以内，且从 0.20 起
old = '''	# 背板 4
	for i in range(4):
		out.append(_part(Vector3(0.0, 0.20 + float(i) * (height - 0.30) / 3.0, -d + 0.01),
			Vector3(2.0 * w - 0.10, (height - 0.30) / 4.0, 0.012), "wood", wear + 0.15))'''
new = '''	# 背板 4（顶边不超过 height）
	var back_h: float = (height - 0.30) / 4.0
	for i in range(4):
		var cy: float = 0.20 + back_h * (float(i) + 0.5)
		out.append(_part(Vector3(0.0, cy, -d + 0.01),
			Vector3(2.0 * w - 0.10, back_h * 0.92, 0.012), "wood", wear + 0.15))'''
if old in src:
    src = src.replace(old, new, 1)
    print("shelf back panel fixed")
else:
    print("shelf anchor not found")

# 2) shelf 侧板高度也检查
old2 = '''	# 侧板 4
	for sx in [-1.0, 1.0]:
		for i in range(2):
			out.append(_part(Vector3(sx * (w - 0.008), 0.30 + float(i) * height * 0.42, 0.0),
				Vector3(0.012, height * 0.40, 2.0 * d - 0.05), "wood", wear + 0.15))'''
new2 = '''	# 侧板 4（顶边不超过 height）
	for sx in [-1.0, 1.0]:
		for i in range(2):
			var sy: float = 0.30 + height * 0.42 * float(i) * 0.55
			out.append(_part(Vector3(sx * (w - 0.008), sy, 0.0),
				Vector3(0.012, height * 0.34, 2.0 * d - 0.05), "wood", wear + 0.15))'''
if old2 in src:
    src = src.replace(old2, new2, 1)
    print("shelf side panels fixed")
else:
    print("shelf side anchor not found")

# 3) counter：补足到 32 块（台面器物不足时补）
old3 = '''	# 台面器物 6
	for i in range(6):
		out.append(_part(Vector3(rng.randf_range(-l + 0.15, l - 0.15), height + 0.06,
			rng.randf_range(-w + 0.10, w - 0.10)),
			Vector3(rng.randf_range(0.08, 0.16), rng.randf_range(0.08, 0.14), 0.08),
			"plastic" if rng.randf() < 0.5 else "paper", wear + 0.3))'''
new3 = '''	# 台面器物 8
	for i in range(8):
		out.append(_part(Vector3(rng.randf_range(-l + 0.15, l - 0.15), height + 0.06,
			rng.randf_range(-w + 0.10, w - 0.10)),
			Vector3(rng.randf_range(0.08, 0.16), rng.randf_range(0.08, 0.14), 0.08),
			"plastic" if rng.randf() < 0.5 else "paper", wear + 0.3))'''
if old3 in src:
    src = src.replace(old3, new3, 1)
    print("counter items 6->8")
else:
    print("counter anchor not found")

# 4) counter 高度：台面 y = height - 0.02，厚 0.04 → 顶到 height。台面器物再加 0.06 就超了。
#    把器物放在台面顶部，不再抬高
old4 = '''		out.append(_part(Vector3(rng.randf_range(-l + 0.15, l - 0.15), height + 0.06,
			rng.randf_range(-w + 0.10, w - 0.10)),
			Vector3(rng.randf_range(0.08, 0.16), rng.randf_range(0.08, 0.14), 0.08),
			"plastic" if rng.randf() < 0.5 else "paper", wear + 0.3))'''
new4 = '''		out.append(_part(Vector3(rng.randf_range(-l + 0.15, l - 0.15), height + 0.035,
			rng.randf_range(-w + 0.10, w - 0.10)),
			Vector3(rng.randf_range(0.08, 0.16), 0.06, 0.08),
			"plastic" if rng.randf() < 0.5 else "paper", wear + 0.3))'''
if old4 in src:
    src = src.replace(old4, new4, 1)
    print("counter item height fixed")

p.write_text(src, encoding="utf-8")
print("done")
