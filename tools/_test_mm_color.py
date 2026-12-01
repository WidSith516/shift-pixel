import pathlib
import subprocess
import sys

# 单独测：MultiMesh + 自定义 shader 的实例色，最小可复现用例。
probe = pathlib.Path(r"D:\shift-pixel\prototype\tests\_diag_mm_color.gd")
probe.write_text('''extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(0); return
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 240)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 3)
	vp.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3.ZERO, Vector3.UP)
	cam.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, 20, 0)
	light.light_energy = 1.0
	vp.add_child(light)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	# 给 box 加白色顶点色层
	var st := SurfaceTool.new()
	st.create_from(box, 0)
	var arr: Array = st.commit_to_arrays()
	var vc: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var cols := PackedColorArray(); cols.resize(vc)
	for i in range(vc): cols[i] = Color(1,1,1,1)
	arr[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mm.mesh = mesh
	mm.instance_count = 2
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(-0.7, 0, 0)))
	mm.set_instance_color(0, Color(1, 0, 0))
	mm.set_instance_transform(1, Transform3D(Basis.IDENTITY, Vector3(0.7, 0, 0)))
	mm.set_instance_color(1, Color(0, 1, 0))

	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode specular_disabled;
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	EMISSION = COLOR.rgb * 0.2;
}
"""
	mat.shader = sh
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	vp.add_child(mmi)

	for i in range(20):
		await process_frame
	var img: Image = vp.get_texture().get_image()
	# 采样左右两个方块中心
	var w := img.get_width(); var h := img.get_height()
	var lc: Color = img.get_pixel(int(w * 0.36), int(h * 0.5))
	var rc: Color = img.get_pixel(int(w * 0.64), int(h * 0.5))
	print("LEFT=", lc, " RIGHT=", rc)
	var ok := lc.r > 0.2 and lc.g < 0.15 and rc.g > 0.2 and rc.r < 0.15
	print("RESULT instance_color_works=", ok)
	quit(0)

func run() -> void:
	await _run()
''', encoding="utf-8")

r = subprocess.run([r"D:\saint_ruin\tools\godot\godot_console.exe", "--path",
                    r"D:\shift-pixel\prototype", "--resolution", "800x600",
                    "--script", "res://tests/_diag_mm_color.gd"],
                   capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=180)
print([l for l in (r.stdout or "").splitlines() if "LEFT=" in l or "RESULT" in l])
print("ERR", [l for l in (r.stderr or "").splitlines() if "SHADER" in l][:3])
