extends SceneTree
## 精神核分形探针。
##
## 验证（对应"可读性 / 流光 / 生长 / 橘色可辨"四条反馈）：
##   1. shader 编译、uniform 齐备
##   2. 四个核类型给出四张不同画面（核生成对应内容）
##   3. growth 0→1 时亮部显著增加（看得见生长）
##   4. arousal 提高时亮部增加（流光更亮更明显）
##   5. 橘色可辨：亮部像素 r 明显高于 g 与 b（不是发灰的沙色）
##   6. 可读性下限：亮部占比不能太低，也不能糊满屏

const VIEW = preload("res://psyche_fractal_view.gd")
const SHADER_PATH := "res://shaders/psyche_nucleus.gdshader"

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("FX PASS | ", label)
	else:
		failures.append(label)
		printerr("FX FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var shader: Shader = load(SHADER_PATH)
	check(shader != null, "shader_loads")
	if shader == null:
		print("FX SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(1)
		return
	var code := String(shader.code)
	var need := ["nucleus_kind", "growth", "arousal", "valence", "region", "seed", "flow_speed"]
	var missing: Array = []
	for u in need:
		if not code.contains("uniform int " + str(u)) and not code.contains("uniform float " + str(u)) \
			and not code.contains("uniform vec4 " + str(u)):
			missing.append(u)
	check(missing.is_empty(), "uniforms_declared:%s" % str(missing))
	check(code.contains("void fragment()"), "has_fragment_entry")

	if DisplayServer.get_name() == "headless":
		print("FX SKIP | pixel verification (headless dummy renderer)")
		print("FX SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(0 if failures.is_empty() else 1)
		return

	var vp := SubViewport.new()
	vp.size = Vector2i(480, 360)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(view)
	await process_frame
	check(view.has_shader(), "view_has_shader_material")

	# ── 2. 四种核 ──
	var shots := {}
	for kind in range(4):
		view.apply_profile({"nucleus": kind, "valence": -0.2, "arousal": 0.5,
			"region": [0.8, 0.6, 0.7, 0.5], "seed": 0.4})
		await _settle(view, 4)
		var img: Image = vp.get_texture().get_image()
		shots["k%d" % kind] = _stats(img)
		print("FX SHOT nucleus_%d %s" % [kind, str(shots["k%d" % kind])])
	var ksigs := {}
	for k in range(4):
		ksigs[str((shots["k%d" % k] as Dictionary)["sig"])] = k
	check(ksigs.size() == 4, "nuclei_produce_distinct_forms:%d/4" % ksigs.size())

	# ── 3. 生长 ──
	view.apply_profile({"nucleus": 0, "valence": -0.3, "arousal": 0.6,
		"region": [0.9, 0.4, 0.6, 0.5], "seed": 0.4})
	# 立刻取一帧 = 刚开始长
	await process_frame
	var early: Dictionary = _stats(vp.get_texture().get_image())
	await _settle(view, 40)
	var late: Dictionary = _stats(vp.get_texture().get_image())
	print("FX GROW early=%s late=%s" % [str(early["bright"]), str(late["bright"])])
	check(float(late["bright"]) > float(early["bright"]) * 1.3,
		"growth_visible:%.4f->%.4f" % [float(early["bright"]), float(late["bright"])])

	# ── 4. 唤起 → 流光更亮 ──
	view.apply_profile({"nucleus": 2, "valence": -0.5, "arousal": 0.05,
		"region": [0.5, 0.5, 0.9, 0.4], "seed": 0.4})
	await _settle(view, 30)
	var low: Dictionary = _stats(vp.get_texture().get_image())
	view.apply_profile({"nucleus": 2, "valence": -0.5, "arousal": 0.95,
		"region": [0.5, 0.5, 0.9, 0.4], "seed": 0.4})
	await _settle(view, 30)
	var high: Dictionary = _stats(vp.get_texture().get_image())
	print("FX AROUSAL low=%s high=%s" % [str(low["bright"]), str(high["bright"])])
	check(float(high["bright"]) > float(low["bright"]),
		"arousal_raises_flow:%.4f<%.4f" % [float(low["bright"]), float(high["bright"])])

	# ── 5. 橘色可辨 ──
	check(float(high["r_over_b"]) > 1.25, "orange_r_over_b:%.2f" % float(high["r_over_b"]))
	check(float(high["r_over_g"]) > 1.10, "orange_r_over_g:%.2f" % float(high["r_over_g"]))

	# ── 6. 可读性区间 ──
	check(float(high["bright"]) > 0.02, "not_too_dark:%.3f" % float(high["bright"]))
	check(float(high["bright"]) < 0.55, "not_flooded:%.3f" % float(high["bright"]))
	check(int(high["colors"]) > 60, "enough_gradient:%d" % int(high["colors"]))

	print("FX SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _settle(view, frames: int) -> void:
	for i in range(frames):
		await process_frame


func _stats(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var bright := 0
	var total := 0
	var colors := {}
	var sig := 0
	var sum_r := 0.0
	var sum_g := 0.0
	var sum_b := 0.0
	var n_bright := 0
	for y in range(0, h, 3):
		for x in range(0, w, 3):
			var c := img.get_pixel(x, y)
			total += 1
			var v := c.get_luminance()
			if v > 0.30:
				bright += 1
				sum_r += c.r
				sum_g += c.g
				sum_b += c.b
				n_bright += 1
			colors["%d_%d_%d" % [int(c.r * 16.0), int(c.g * 16.0), int(c.b * 16.0)]] = true
			sig = (sig * 31 + int(c.r * 255.0) * 7 + int(c.g * 255.0) * 13 + int(c.b * 255.0) * 17) % 1000000007
	var nb := maxf(1.0, float(n_bright))
	return {
		"bright": float(bright) / float(maxi(1, total)),
		"colors": colors.size(),
		"r_over_b": (sum_r / nb) / maxf(0.001, sum_b / nb),
		"r_over_g": (sum_r / nb) / maxf(0.001, sum_g / nb),
		"sig": sig,
	}