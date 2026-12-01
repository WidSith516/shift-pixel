extends SceneTree
## 角色细体素管线探针：证明角色不再是 25 个大盒子，而是真的体素格 + 表面剔除 + 单次 Multiblock。
const AVATAR = preload("res://voxel_avatar.gd")
const BODY = preload("res://voxel_body.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("VB PASS | ", label)
	else:
		failures.append(label)
		printerr("VB FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var factory = FACTORY.new()
	factory.setup(20261108)
	var roster: Array = factory.make_roster(8, 20261108)
	check(roster.size() == 8, "roster_built:%d" % roster.size())

	var avatars: Array = []
	for p in roster:
		var a: Dictionary = p.get("avatar", {})
		if not a.is_empty():
			avatars.append(a)
	check(avatars.size() == 8, "avatars_present:%d" % avatars.size())

	var builder = AVATAR.new()
	root.add_child(builder)
	await process_frame

	# 1. 部件盒仍然存在（两种模式共用同一份几何定义）
	var parts: Array = builder.parts_of(avatars[0])
	check(parts.size() >= 12, "parts_collected:%d" % parts.size())
	var has_size := true
	for b in parts:
		if not (b.get("size", Vector3.ZERO) is Vector3) or (b.get("size") as Vector3).length() < 0.001:
			has_size = false
			break
	check(has_size, "all_parts_have_size")

	# 2. 栅格化：实心格 → 表面格，比例必须显著下降
	var vox: Dictionary = BODY.voxelize(parts, 0.06)
	var solid: int = (vox.get("cells", {}) as Dictionary).size()
	check(solid > 500, "solid_cells:%d" % solid)
	var surf: Dictionary = BODY.surface_cells(vox.get("cells", {}))
	check(surf.size() > 100, "surface_cells:%d" % surf.size())
	check(surf.size() < solid, "surface_below_solid:%d<%d" % [surf.size(), solid])
	var ratio := float(surf.size()) / maxf(1.0, float(solid))
	check(ratio < 0.85, "surface_ratio:%.2f" % ratio)

	# 3. 尺寸合理：1.5–1.9 m 高
	var st: Dictionary = BODY.stats(vox)
	check(float(st.height_m) > 1.4 and float(st.height_m) < 2.0, "height_m:%.2f" % st.height_m)
	check(float(st.width_m) > 0.2 and float(st.width_m) < 1.2, "width_m:%.2f" % st.width_m)

	# 4. 颜色不是单一色（体素里能分出衣物/皮肤/遮挡/配件）
	check(int(st.distinct_colors) >= 3, "distinct_colors:%d" % st.distinct_colors)

	# 5. 格尺寸可调：0.04 比 0.08 更细
	var fine: Dictionary = BODY.voxelize(parts, 0.04)
	var coarse: Dictionary = BODY.voxelize(parts, 0.08)
	check((fine.get("cells", {}) as Dictionary).size() > (coarse.get("cells", {}) as Dictionary).size(),
		"finer_cell_more_voxels:%d>%d" % [(fine.get("cells", {}) as Dictionary).size(),
			(coarse.get("cells", {}) as Dictionary).size()])

	# 6. 真正建出场景节点：一个 VoxelBody，内部是 MultiMesh 而不是几十个 MeshInstance3D
	builder.build(avatars[0], "voxel")
	await process_frame
	var body_root: Node = builder.get_node_or_null("Parts/VoxelBody")
	check(body_root != null, "voxel_body_node_created")
	check(str(builder.last_stats.get("detail", "")) == "voxel", "stats_detail:voxel")
	var mm_count := 0
	var box_count := 0
	if body_root != null:
		mm_count = _count_mm(body_root)
		box_count = _count_boxmesh(body_root)
	check(mm_count >= 1, "multimesh_instances:%d" % mm_count)
	check(box_count == 0, "no_per_part_boxmesh:%d" % box_count)
	check(int(builder.last_stats.get("surface_cells", 0)) > 100,
		"emitted_cells:%d" % int(builder.last_stats.get("surface_cells", 0)))

	# 7. coarse 模式仍可用（回退路径不能坏）
	builder.build(avatars[0], "coarse")
	await process_frame
	var coarse_boxes := _count_boxmesh(builder.get_node("Parts"))
	check(coarse_boxes >= 12, "coarse_fallback_boxes:%d" % coarse_boxes)

	# 8. 不同角色产生不同的体素签名（不是同一个模子）
	var sigs: Dictionary = {}
	for a in avatars:
		var v: Dictionary = BODY.voxelize(builder.parts_of(a), 0.06)
		var s: Dictionary = BODY.stats(v)
		sigs[str(s.bounds)] = true
	check(sigs.size() >= 6, "distinct_bodies:%d/8" % sigs.size())

	print("VB SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _count_mm(node: Node) -> int:
	var n := 0
	if node is MultiMeshInstance3D:
		n += 1
	for c in node.get_children():
		n += _count_mm(c)
	return n

func _count_boxmesh(node: Node) -> int:
	var n := 0
	if node is MeshInstance3D and not (node is MultiMeshInstance3D):
		if (node as MeshInstance3D).mesh is BoxMesh:
			n += 1
	for c in node.get_children():
		n += _count_boxmesh(c)
	return n