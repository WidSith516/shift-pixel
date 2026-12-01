extends SceneTree
## 真实渲染探针：在窗口模式下把角色渲染到 SubViewport，量像素。
##
## 为什么需要它：headless 的 Dummy 渲染器不保存 MultiMesh 实例缓冲，
## 所有"体素是否画对了"的断言在 headless 下都会假通过或假失败。
## 这里做一次真渲染，用包围盒与覆盖率证明：
##   1. 角色真的画出来了（覆盖率在合理区间，不是空场景也不是糊满屏）
##   2. 比例是对的（高宽比约 1.7–3.0，人形而不是方块）
##   3. 体素之间不重叠糊死（边缘像素占比足够高，说明有细节而不是一坨）
##   4. 换姿态后画面真的变了

const AVATAR = preload("res://voxel_avatar.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("AR PASS | ", label)
	else:
		failures.append(label)
		printerr("AR FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("AR skipped: headless (dummy renderer cannot verify pixels)")
		print("AR SUMMARY | passes=0 failures=0 skipped=1")
		quit(0)
		return

	var factory = FACTORY.new()
	factory.setup(20261108)
	var roster: Array = factory.make_roster(8, 20261108)
	var person: Dictionary = roster[0]

	var vp := SubViewport.new()
	vp.size = Vector2i(640, 800)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	root.add_child(vp)

	var world := Node3D.new()
	vp.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.04, 0.07, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.52, 0.50)
	e.ambient_light_energy = 0.6
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 42, 0)
	sun.light_energy = 1.25
	world.add_child(sun)

	var builder = AVATAR.new()
	world.add_child(builder)
	for i in range(4):
		await process_frame

	builder.build_rig(person.avatar, {"fatigue": 10, "wellness": 95, "sick": false,
		"injured": false, "anger": 15, "build": 1.0}, "idle", 0.030)
	for i in range(6):
		await process_frame

	var bounds: Vector3 = builder.bounds()
	check(bounds.y > 1.5 and bounds.y < 2.0, "bounds_height:%.2f" % bounds.y)
	check(bounds.x > 0.4 and bounds.x < 0.9, "bounds_width:%.2f" % bounds.x)

	var cam := Camera3D.new()
	cam.fov = 32.0
	world.add_child(cam)
	var target_y := bounds.y * 0.52
	cam.position = Vector3(bounds.y * 0.85, target_y, bounds.y * 2.05)
	cam.look_at(Vector3(0.0, target_y, 0.0), Vector3.UP)
	cam.current = true

	for i in range(10):
		await process_frame

	var img: Image = vp.get_texture().get_image()
	check(img != null and img.get_width() > 0, "image_grabbed:%dx%d" % [img.get_width(), img.get_height()])

	var m := _measure(img)
	print("AR MEASURE ", m)
	# 1) 真的画出来了
	check(float(m["coverage"]) > 0.05, "figure_present:%.1f%%" % (float(m["coverage"]) * 100.0))
	# 2) 不是糊满屏（1 米立方体糊死时会接近 100%）
	check(float(m["coverage"]) < 0.75, "not_a_blob:%.1f%%" % (float(m["coverage"]) * 100.0))
	# 3) 人形比例
	check(float(m["aspect"]) > 1.6 and float(m["aspect"]) < 3.4, "human_aspect:%.2f" % float(m["aspect"]))
	# 4) 有内部细节（边缘像素占比不能太低，否则是纯色块）
	var detail_density := float(m["edge_ratio"]) / maxf(float(m["coverage"]), 0.01)
	check(detail_density > 0.08, "has_detail:%.3f (edge/coverage)" % detail_density)
	# 5) 颜色不是单一色（顶点色 / 材质生效）
	check(int(m["colors"]) > 24, "has_colors:%d" % int(m["colors"]))

	# 6) 换姿态画面要变
	var before := str(m["sig"])
	builder.build_rig(person.avatar, {"fatigue": 10, "wellness": 95, "sick": false,
		"injured": false, "anger": 15, "build": 1.0}, "carry", 0.030)
	for i in range(8):
		await process_frame
	var m2 := _measure(vp.get_texture().get_image())
	check(str(m2["sig"]) != before, "pose_changes_pixels")

	print("AR SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _measure(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var bg := img.get_pixel(2, 2)
	var minx := w
	var miny := h
	var maxx := -1
	var maxy := -1
	var inside := 0
	var total := w * h
	var colors := {}
	var sig := 0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var c := img.get_pixel(x, y)
			var d := absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b)
			if d > 0.06:
				inside += 1
				minx = mini(minx, x)
				miny = mini(miny, y)
				maxx = maxi(maxx, x)
				maxy = maxi(maxy, y)
				colors["%d_%d_%d" % [int(c.r * 24), int(c.g * 24), int(c.b * 24)]] = true
				sig = (sig * 31 + int(c.r * 255.0) * 7 + int(c.g * 255.0) * 13 + int(c.b * 255.0) * 17) % 1000000007
	var bw := maxi(1, maxx - minx)
	var bh := maxi(1, maxy - miny)
	# 边缘像素：与相邻采样差异明显的点，用来判断"有细节"而不是纯色块
	var edge := 0
	for y in range(2, h - 2, 4):
		for x in range(2, w - 2, 4):
			var c1 := img.get_pixel(x, y)
			var c2 := img.get_pixel(x + 2, y)
			if absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b) > 0.12:
				edge += 1
	var samples := maxi(1, (h / 2) * (w / 2))
	var edge_samples := maxi(1, ((h - 4) / 4) * ((w - 4) / 4))
	return {
		"coverage": float(inside) / float(samples),
		"aspect": float(bh) / float(bw),
		"box": [minx, miny, maxx, maxy],
		"colors": colors.size(),
		"edge_ratio": float(edge) / float(edge_samples),
		"sig": sig,
	}