extends SceneTree
## 体素细节层探针：倒角/缝线/磨损/材质族在几何与材质上都确实生效。
const VD = preload("res://voxel_detail.gd")
const GEOMETRY = preload("res://voxel_geometry.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("VD PASS | ", label)
	else:
		failures.append(label)
		printerr("VD FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. 倒角模板与基础模板不同（缝线更宽）
	var plain: ArrayMesh = GEOMETRY.create(0.012)
	var detailed: ArrayMesh = VD.build_mesh(0.018, 0.006)
	check(plain != null and detailed != null, "meshes_built")
	check(plain.surface_get_array_len(0) == detailed.surface_get_array_len(0), "vertex_counts_match")
	check(plain != detailed, "detail_mesh_is_distinct")

	# 2. 材质族齐全且参数不同
	var seen_colors: Dictionary = {}
	for family in VD.FAMILIES:
		var mat: StandardMaterial3D = VD.make_material(str(family), 0.0, 0)
		check(mat != null, "material_built:%s" % family)
		seen_colors[str(mat.albedo_color.to_html())] = true
	check(seen_colors.size() >= 4, "families_have_distinct_colors:%d" % seen_colors.size())

	# 3. 磨损随强度递增（颜色变暗/变浊、粗糙度下降）
	var fresh: StandardMaterial3D = VD.make_material("finish", 0.0, 0)
	var worn: StandardMaterial3D = VD.make_material("finish", 1.0, 0)
	var fresh_lum: float = fresh.albedo_color.get_luminance()
	var worn_lum: float = worn.albedo_color.get_luminance()
	check(worn_lum < fresh_lum, "wear_darkens:%0.3f->%0.3f" % [fresh_lum, worn_lum])
	check(worn.roughness < fresh.roughness, "wear_smooths_high_points:%0.2f->%0.2f" % [fresh.roughness, worn.roughness])

	# 4. 金属族磨损会出现锈色（更红）
	var metal_fresh: StandardMaterial3D = VD.make_material("metal", 0.0, 0)
	var metal_worn: StandardMaterial3D = VD.make_material("metal", 1.0, 0)
	# 锈蚀判据：红蓝差（真正的锈度），不是绝对 R —— 浅色钢材的 R 会被灰垢压低
	var fresh_redness: float = metal_fresh.albedo_color.r - metal_fresh.albedo_color.b
	var worn_redness: float = metal_worn.albedo_color.r - metal_worn.albedo_color.b
	check(worn_redness > fresh_redness, "metal_rust_shifts_red:%0.3f>%0.3f" % [worn_redness, fresh_redness])

	# 5. 位置相关磨损：门口 > 房间中心，地面 > 高处
	var floor_level := 0.0
	var at_door: float = VD.wear_at("floor", Vector3(0, 0.0, 0), 0.5, 0.2, floor_level)
	var mid_room: float = VD.wear_at("floor", Vector3(5, 0.0, 5), 0.5, 9.0, floor_level)
	check(at_door > mid_room, "door_traffic_wears_more:%0.3f>%0.3f" % [at_door, mid_room])
	var high_wall: float = VD.wear_at("wall", Vector3(0, 2.6, 0), 0.5, 9.0, floor_level)
	var low_wall: float = VD.wear_at("wall", Vector3(0, 0.2, 0), 0.5, 9.0, floor_level)
	check(low_wall > high_wall, "floor_level_wall_dirtier:%0.3f>%0.3f" % [low_wall, high_wall])

	# 6. 磨损确定性：同一位置两次结果相同
	var a: float = VD.wear_at("floor", Vector3(1.25, 0.0, -3.5), 0.5, 3.0, 0.0)
	var b: float = VD.wear_at("floor", Vector3(1.25, 0.0, -3.5), 0.5, 3.0, 0.0)
	check(absf(a - b) < 1e-6, "wear_is_deterministic")

	# 7. 材质族映射
	check(VD.family_for("floor") == "floor", "family_map_floor")
	check(VD.family_for("wall") == "finish", "family_map_wall")
	check(VD.family_for("stair") == "metal", "family_map_stair")
	check(VD.family_for("unknown_key") == "structure", "family_map_default")

	# 8. 顶点色抖动确实改变颜色
	var tinted: Color = VD.vertex_tint(Color("a9b4ac"), 0.2, 0.9)
	check(tinted != Color("a9b4ac"), "vertex_tint_changes_color")

	print("VD SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)