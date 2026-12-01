extends SceneTree
## PBR 绑定探针：材质库加载、贴图存在、灰盒使用 PBR。
const MATLIB = preload("res://material_library.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("PBR PASS | ", label)
	else:
		failures.append(label)
		printerr("PBR FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. 材质库加载
	var lib = MATLIB.new()
	var table: Dictionary = lib.make()
	check(table.size() >= 8, "materials_loaded:%d" % table.size())

	# 2. 每种材质都有 albedo
	var with_albedo := 0
	var with_normal := 0
	var with_rough := 0
	for k in table:
		var m: StandardMaterial3D = table[k]
		if m.albedo_texture != null:
			with_albedo += 1
		if m.normal_texture != null:
			with_normal += 1
		if m.roughness_texture != null:
			with_rough += 1
	check(with_albedo >= 8, "albedo_maps:%d" % with_albedo)
	check(with_normal >= 8, "normal_maps:%d" % with_normal)
	check(with_rough >= 8, "orm_maps:%d" % with_rough)

	# 3. 贴图文件真实存在
	var files := 0
	var dir := DirAccess.open("res://art/materials/")
	if dir != null:
		dir.list_dir_begin()
		var n := dir.get_next()
		while n != "":
			if n.ends_with(".png"):
				files += 1
			n = dir.get_next()
		dir.list_dir_end()
	check(files >= 24, "png_files:%d" % files)

	# 4. 灰盒视图能实例化并带 PBR
	var view = preload("res://graybox_3d_view.gd").new()
	root.add_child(view)
	await process_frame
	var palette: Dictionary = view.palette
	check(palette.size() >= 10, "palette_size:%d" % palette.size())
	var pbr_count := 0
	for k in palette:
		var m: StandardMaterial3D = palette[k]
		if m.albedo_texture != null:
			pbr_count += 1
	check(pbr_count >= 5, "graybox_uses_pbr:%d" % pbr_count)

	print("PBR_SUMMARY_JSON ", JSON.stringify({
		"materials": table.size(),
		"albedo": with_albedo,
		"normal": with_normal,
		"orm": with_rough,
		"graybox_pbr": pbr_count,
	}))
	print("PBR SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)