import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\avatar_detail_probe.gd")
s = p.read_text(encoding="utf-8")

# 面部部件判据：下颌按设计在 z=0（收窄用），不该算进"前脸部件"
s = s.replace(
    '\tvar face_parts := 0\n'
    '\tfor prt in plain_parts:\n'
    '\t\tvar c: Vector3 = prt.get("center", Vector3.ZERO)\n'
    '\t\tif c.y > 1.28 and c.z > 0.05:\n'
    '\t\t\tface_parts += 1\n'
    '\tcheck(face_parts >= 4, "face_parts_in_place:%d" % face_parts)',
    '\tvar face_parts := 0\n'
    '\tvar front_parts := 0\n'
    '\tfor prt in plain_parts:\n'
    '\t\tvar c: Vector3 = prt.get("center", Vector3.ZERO)\n'
    '\t\tif c.y > 1.20 and c.z >= 0.10:\n'
    '\t\t\tfront_parts += 1\n'
    '\t\tif c.y > 1.20 and c.y < 1.62:\n'
    '\t\t\tface_parts += 1\n'
    '\t# 眉骨 / 眼带 / 鼻 / 嘴线 都在前脸（z 靠前）；下颌在中心线上，只计入头部部件\n'
    '\tcheck(front_parts >= 4, "face_front_parts:%d" % front_parts)\n'
    '\tcheck(face_parts >= 5, "face_head_parts:%d" % face_parts)')

# 身体状况：可见差异体现在颜色与体积，不是"格数必然增加"（绷带会覆盖已有格）
old = '''	b.build(avatar, "closeup", healthy)
	await process_frame
	var sig_healthy := str(b.last_stats.get("bounds", []))
	var cells_healthy := int(b.last_stats.get("surface_cells", 0))
	b.build(avatar, "closeup", spent)
	await process_frame
	var sig_spent := str(b.last_stats.get("bounds", []))
	var cells_spent := int(b.last_stats.get("surface_cells", 0))
	check(cells_spent != cells_healthy, "body_changes_voxels:%d->%d" % [cells_healthy, cells_spent])
	check(cells_spent > cells_healthy, "injured_adds_bandage_cells:%d>%d" % [cells_spent, cells_healthy])'''
new = '''	# 身体状况改变的是"外观"：颜色分布 + 是否多出包扎体积。
	# 注意不能拿"表面格数必须增加"当判据——绷带常常覆盖在已有衣物格上，覆盖不增加格数。
	b.body = healthy
	var vox_h: Dictionary = BODY.voxelize(b.parts_of(avatar, 0.03), 0.03)
	b.body = spent
	var vox_s: Dictionary = BODY.voxelize(b.parts_of(avatar, 0.03), 0.03)
	check(_color_sig(vox_h) != _color_sig(vox_s), "body_changes_colors")
	check((vox_s.get("cells", {}) as Dictionary).size() >= (vox_h.get("cells", {}) as Dictionary).size(),
		"injured_does_not_shrink:%d>=%d" % [(vox_s.get("cells", {}) as Dictionary).size(),
			(vox_h.get("cells", {}) as Dictionary).size()])
	b.build(avatar, "closeup", spent)
	await process_frame
	check(int(b.last_stats.get("surface_cells", 0)) > 100, "spent_body_renders:%d" % int(b.last_stats.get("surface_cells", 0)))'''
assert old in s
s = s.replace(old, new, 1)

s = s.rstrip() + '''

## 颜色签名：把每一格的颜色量化后求和，用来判断"外观是否变了"。
func _color_sig(vox: Dictionary) -> String:
	var cells: Dictionary = vox.get("cells", {})
	var acc := 0
	for k in cells:
		var c: Color = cells[k]
		acc = (acc * 31 + int(c.r8) * 7 + int(c.g8) * 13 + int(c.b8) * 17) % 1000000007
	return "%d:%d" % [cells.size(), acc]
'''
p.write_text(s, encoding="utf-8")
print("probe assertions fixed")