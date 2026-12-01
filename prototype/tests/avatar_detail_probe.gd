extends SceneTree
## 角色细节与身体状况探针。
##
## 验证三件事：
##   1. 三档体素粒度真的不同（closeup 0.03 / game 0.045 / far 0.06）
##   2. 简化面部结构在细档位里真的出现了（多出眉骨/眼带/鼻/嘴线/下颌 5 组部件）
##   3. 身体状况会改变结果（疲劳/病态 → 肤色与体态不同，签名不同）

const AVATAR = preload("res://voxel_avatar.gd")
const BODY = preload("res://voxel_body.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("AD PASS | ", label)
	else:
		failures.append(label)
		printerr("AD FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var factory = FACTORY.new()
	factory.setup(20261108)
	var roster: Array = factory.make_roster(8, 20261108)
	var avatar: Dictionary = (roster[0] as Dictionary).get("avatar", {})
	check(not avatar.is_empty(), "avatar_present")

	var b = AVATAR.new()
	root.add_child(b)
	await process_frame

	# ── 1. 三档粒度 ──
	var parts: Array = b.parts_of(avatar)
	check(parts.size() >= 35, "detail_parts:%d" % parts.size())
	var counts := {}
	for preset in ["closeup", "game", "far"]:
		var cell := float(AVATAR.CELL_PRESETS[preset])
		var vox: Dictionary = BODY.voxelize(parts, cell)
		var surf: Dictionary = BODY.surface_cells(vox["cells"])
		counts[preset] = surf.size()
		check(surf.size() > 100, "%s_surface:%d" % [preset, surf.size()])
	check(counts["closeup"] > counts["game"], "closeup_finer_than_game:%d>%d" % [counts["closeup"], counts["game"]])
	check(counts["game"] > counts["far"], "game_finer_than_far:%d>%d" % [counts["game"], counts["far"]])

	# ── 2. 面部结构 ──
	var plain: Dictionary = avatar.duplicate(true)
	plain["face_style"] = "plain"
	var blank: Dictionary = avatar.duplicate(true)
	blank["face_style"] = "blank"
	var plain_parts: Array = b.parts_of(plain, 0.03)
	var blank_parts: Array = b.parts_of(blank, 0.03)
	check(plain_parts.size() >= blank_parts.size() + 5,
		"face_adds_parts:%d>=%d+5" % [plain_parts.size(), blank_parts.size()])
	# 面部部件都在头部高度区间（1.3–1.8 m）且贴着前脸
	var face_parts := 0
	var front_parts := 0
	for prt in plain_parts:
		var c: Vector3 = prt.get("center", Vector3.ZERO)
		if c.y > 1.20 and c.z >= 0.10:
			front_parts += 1
		if c.y > 1.20 and c.y < 1.62:
			face_parts += 1
	# 眉骨 / 眼带 / 鼻 / 嘴线 都在前脸（z 靠前）；下颌在中心线上，只计入头部部件
	check(front_parts >= 4, "face_front_parts:%d" % front_parts)
	check(face_parts >= 5, "face_head_parts:%d" % face_parts)

	# ── 3. 身体状况 ──
	var healthy := {"fatigue": 5, "wellness": 95, "sick": false, "injured": false, "anger": 10}
	var spent := {"fatigue": 95, "wellness": 5, "sick": true, "injured": true, "anger": 70}
	# 身体状况改变的是"外观"：颜色分布 + 是否多出包扎体积。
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
	check(int(b.last_stats.get("surface_cells", 0)) > 100, "spent_body_renders:%d" % int(b.last_stats.get("surface_cells", 0)))

	# 肤色：疲劳/病态必须变暗或去饱和（先显式设置 body 再取样，避免顺序影响）
	b.body = healthy
	var skin_healthy: Color = b._skin(avatar)
	b.body = spent
	var skin_spent: Color = b._skin(avatar)
	check(skin_spent != skin_healthy, "skin_tint_changes")
	check(skin_spent.get_luminance() < skin_healthy.get_luminance() or
		skin_spent.s < skin_healthy.s, "skin_gets_paler_or_darker")

	# 体态：疲劳会让人前倾下沉
	var n1 := Node3D.new()
	root.add_child(n1)
	b.body = healthy
	b._apply_posture_voxel(avatar, n1)
	var lean_healthy: float = n1.rotation.x
	var y_healthy: float = n1.position.y
	b.body = spent
	b._apply_posture_voxel(avatar, n1)
	check(absf(n1.rotation.x) > absf(lean_healthy), "fatigue_leans_more:%.3f>%.3f" % [n1.rotation.x, lean_healthy])
	check(n1.position.y < y_healthy - 0.001, "fatigue_sinks:%.3f<%.3f" % [n1.position.y, y_healthy])

	# ── 4. 8 人仍然互不相同 ──
	var sigs := {}
	for p in roster:
		var a: Dictionary = (p as Dictionary).get("avatar", {})
		if a.is_empty():
			continue
		var v: Dictionary = BODY.voxelize(b.parts_of(a), 0.045)
		sigs[str(BODY.stats(v)["bounds"])] = true
	check(sigs.size() >= 7, "distinct_bodies:%d/8" % sigs.size())

	print("AD SUMMARY | passes=%d failures=%d cells=%s" % [passes, failures.size(), str(counts)])
	quit(0 if failures.is_empty() else 1)

## 颜色签名：把每一格的颜色量化后求和，用来判断"外观是否变了"。
func _color_sig(vox: Dictionary) -> String:
	var cells: Dictionary = vox.get("cells", {})
	var acc := 0
	for k in cells:
		var c: Color = cells[k]
		acc = (acc * 31 + int(c.r8) * 7 + int(c.g8) * 13 + int(c.b8) * 17) % 1000000007
	return "%d:%d" % [cells.size(), acc]
