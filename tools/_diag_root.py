import pathlib

# 两个问题都指向同一件事：**改动的 shader/光照没有生效** ——
# 因为 _cached_mat 是 static-ish 单例，但每次 new VIEW() 都会新建；
# 而探针复用同一个 view，所以光照应该是新的……
# 真正的怀疑：set_growth 里 _apply_growth 没被调用（可能被前面的 return 挡住）。
# 同时冷色 0%：说明 shader 的 cool_tint 从未进入画面 —— 可能 ALBEDO 的
# 冷暖 mix 被 emission 覆盖，或 depth01 恒为 0（local_pos 用错）。
# 直接打印 shader 参数与 growth 状态确认。

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\_diag_root.py")
p.write_text('''extends SceneTree
const LAYOUT = preload("res://psyche_root_layout.gd")
const VIEW = preload("res://psyche_root_view.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(0); return
	root.size = Vector2i(760, 560)
	var layout = LAYOUT.new()
	var ev: Array = []
	for i in range(9):
		ev.append({"id": "ev_%d" % i, "dim": i % 4, "weight": 0.6, "age": float(i)/9.0})
	var spec: Dictionary = layout.build({"dimensions":[0.6,0.5,0.4,0.5],"evidence":ev,
		"defenses":[{"id":"d0","dim":1,"intensity":0.8}],"relations":[],
		"factor_weights":{"defence":0.5,"condition":0.18,"need":0.14,"boundary":0.1,"relation":0.04,"institution":0.04}})
	var vp := SubViewport.new(); vp.size = Vector2i(760,560)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new(); vp.add_child(view)
	await process_frame
	view.build(spec)
	for i in range(30): await process_frame
	var mat: ShaderMaterial = view._root_material()
	print("DBG shader null? ", mat.shader == null)
	print("DBG cold_gain=", mat.get_shader_parameter("cold_gain"),
		" cool_tint=", mat.get_shader_parameter("cool_tint"))
	print("DBG rim energy=", view.rim_light.light_energy,
		" color=", view.rim_light.light_color)
	print("DBG grow_amount=", view.grow_amount, " target=", view._grow_target,
		" dist_ref=", view._grow_dist_ref)
	# growth 测试
	view.set_growth(0.15)
	print("DBG after set_growth(0.15) grow=", view.grow_amount)
	for i in range(10): await process_frame
	var low := 0
	for e in view.link_entries:
		var mmi: MultiMeshInstance3D = e["mmi"]
		if mmi.visible: low += mmi.multimesh.instance_count
	print("DBG low link cubes=", low)
	view.set_growth(1.0)
	for i in range(40): await process_frame
	var high := 0
	for e in view.link_entries:
		var mmi: MultiMeshInstance3D = e["mmi"]
		if mmi.visible: high += mmi.multimesh.instance_count
	print("DBG high link cubes=", high)
	quit(0)
''', encoding="utf-8")

# view 的 _root_material 是私有的，探针里直接用也行（GDScript 无真私有）
import subprocess
r = subprocess.run([r"D:\saint_ruin\tools\godot\godot_console.exe", "--path",
                    r"D:\shift-pixel\prototype", "--resolution", "1600x1000",
                    "--script", "res://tests/_diag_root.gd"],
                   capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=240)
for l in (r.stdout or "").splitlines():
    if l.startswith("DBG"):
        print(l)
print("ERR", [x[:90] for x in (r.stderr or "").splitlines() if "SCRIPT ERROR" in x][:3])
