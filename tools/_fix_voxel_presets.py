import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\voxel_avatar.gd")
s = p.read_text(encoding="utf-8")
orig = len(s)

# ── 1. build：档位名（closeup/game/far）也要走体素路径 ──
old = '''	if detail == "voxel" or detail == "auto":
		if _build_voxel(avatar):
			return
		detail = "coarse"'''
new = '''	# "voxel"/"auto" 与三档 preset 名都走体素路径；只有显式 "coarse" 才退回大盒子。
	if detail == "voxel" or detail == "auto" or CELL_PRESETS.has(detail):
		if _build_voxel(avatar):
			return
		detail = "coarse"'''
assert old in s
s = s.replace(old, new, 1)

# ── 2. parts_of：接受档位并同步 face_style（原来它只导出部件，不认 avatar 的面部设置）──
old2 = '''func parts_of(avatar: Dictionary) -> Array:
	var prev_collect := collect
	var prev := collected
	collect = true
	collected = []
	_emit_parts(avatar)
	var out := collected
	collect = prev_collect
	collected = prev
	return out'''
new2 = '''func parts_of(avatar: Dictionary, cell: float = -1.0) -> Array:
	var prev_collect := collect
	var prev := collected
	var prev_cell := cell_size
	var prev_face := face_style
	collect = true
	collected = []
	# 面部风格来自 avatar 本身；不设置的话"简化面部"在导出路径里永远不会生效
	face_style = str(avatar.get("face_style", FACE_DEFAULT))
	if cell > 0.0:
		cell_size = cell
	_emit_parts(avatar)
	var out := collected
	collect = prev_collect
	collected = prev
	cell_size = prev_cell
	face_style = prev_face
	return out'''
assert old2 in s
s = s.replace(old2, new2, 1)

p.write_text(s, encoding="utf-8")
print("voxel_avatar: presets + parts_of fixed, delta:", len(s) - orig)

# ── 3. 探针：肤色对比顺序修正 ──
p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\avatar_detail_probe.gd")
s2 = p2.read_text(encoding="utf-8")
old3 = '''	# 肤色：疲劳/病态必须变暗或去饱和
	var skin_healthy: Color = b._skin(avatar)
	b.body = spent
	var skin_spent: Color = b._skin(avatar)'''
new3 = '''	# 肤色：疲劳/病态必须变暗或去饱和（先显式设置 body 再取样，避免顺序影响）
	b.body = healthy
	var skin_healthy: Color = b._skin(avatar)
	b.body = spent
	var skin_spent: Color = b._skin(avatar)'''
assert old3 in s2
s2 = s2.replace(old3, new3, 1)

# 面部对比：显式传 face_style 与粒度
old4 = '''	var plain_parts: Array = b.parts_of(plain)
	var blank_parts: Array = b.parts_of(blank)'''
new4 = '''	var plain_parts: Array = b.parts_of(plain, 0.03)
	var blank_parts: Array = b.parts_of(blank, 0.03)'''
assert old4 in s2
s2 = s2.replace(old4, new4, 1)
p2.write_text(s2, encoding="utf-8")
print("probe: ordering + explicit cell fixed")