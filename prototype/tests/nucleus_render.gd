extends SceneTree
## 精神核分形渲染：4 种核 × 2 种情感 + 生长序列帧 + 橘色色阶卡。
## 无角色（按要求移除）。

const W := 900
const H := 600

const NUCLEI := [
	{"kind": 0, "id": "n_memory", "name": "记忆核"},
	{"kind": 1, "id": "n_defense", "name": "防御核"},
	{"kind": 2, "id": "n_impulse", "name": "冲动核"},
	{"kind": 3, "id": "n_relation", "name": "关系核"},
]

# 情感 → 参数（valence 负=压抑偏橘红，正=稳定偏青绿；arousal=唤起）
const STATES := {
	"calm": {"valence": 0.35, "arousal": 0.25, "growth": 1.0,
		"region": Vector4(0.55, 0.40, 0.25, 0.85)},
	"tense": {"valence": -0.55, "arousal": 0.90, "growth": 1.0,
		"region": Vector4(0.35, 0.95, 0.90, 0.30)},
}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("NUCLEUS_RENDER skipped: headless")
		quit(0)
		return
	root.size = Vector2i(W, H)

	for n in NUCLEI:
		for st in ["calm", "tense"]:
			var img := await _render(int(n["kind"]), str(st), 1.0)
			if img == null:
				continue
			var key := "%s_%s" % [n["id"], st]
			_emit(key, img)

	# 生长序列：记忆核从 0 长到 1 的 5 帧（证明"动态生长"）
	for i in range(5):
		var g := float(i) / 4.0
		var img2 := await _render(0, "tense", g)
		if img2 != null:
			_emit("growth_%d" % i, img2)

	print("NUCLEUS_RENDER done")
	quit(0)


func _emit(key: String, img: Image) -> void:
	var png := img.save_png_to_buffer()
	print("NUCLEUS_PNG %s %d bytes" % [key, png.size()])
	print("PAYLOAD " + key + " " + Marshalls.raw_to_base64(png))


func _render(kind: int, state_name: String, growth: float) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var shader: Shader = load("res://shaders/psyche_nucleus.gdshader")
	if shader == null:
		print("NUCLEUS_RENDER shader_missing")
		vp.queue_free()
		return null
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var rect := ColorRect.new()
	rect.material = mat
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(rect)

	var st: Dictionary = STATES[state_name]
	mat.set_shader_parameter("nucleus_kind", kind)
	mat.set_shader_parameter("valence", float(st["valence"]))
	mat.set_shader_parameter("arousal", float(st["arousal"]))
	mat.set_shader_parameter("growth", growth)
	mat.set_shader_parameter("region", st["region"])
	mat.set_shader_parameter("seed", 0.31 + float(kind) * 0.17)
	mat.set_shader_parameter("flow_speed", 1.0)

	for i in range(6):
		await process_frame
	var img: Image = vp.get_texture().get_image()
	vp.queue_free()
	await process_frame
	return img