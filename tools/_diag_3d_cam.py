import pathlib
import subprocess

# 最小用例正常 → 说明相机/灯光/网格/实例色都没问题。
# 差异一定在 psyche_graph_3d_view 本身。逐步排查：
#  - WorldEnvironment 的 background 是否把颜色吞了？(BG_COLOR 应该没事)
#  - tonemap FILMIC + exposure 1.12 不至于全黑
#  - 关键：_ready 里先建 camera，但 build() 里 _frame_camera 重设 position；
#    camera.look_at 在 _ready 时相机还没进 SubViewport？要看顺序。
# 直接打印相机朝向与一个节点的 view-space z。

probe = pathlib.Path(r"D:\shift-pixel\prototype\tests\_diag_3d_cam.gd")
probe.write_text('''extends SceneTree
const LAYOUT = preload("res://psyche_graph_3d.gd")
const VIEW = preload("res://psyche_graph_3d_view.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(0); return
	root.size = Vector2i(640, 480)
	var vp := SubViewport.new(); vp.size = Vector2i(640,480)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new(); vp.add_child(view)
	await process_frame
	var cam: Camera3D = view.camera
	print("CAM inside_tree=", cam.is_inside_tree(), " current=", cam.current)
	print("CAM xform origin=", cam.global_transform.origin)
	print("CAM -Z axis=", -cam.global_transform.basis.z)

	var layout = LAYOUT.new()
	var spec: Dictionary = layout.build({"dimensions":[0.9,0.7,0.8,0.6],
		"evidence":[{"id":"e0","dim":0,"weight":0.8,"age":0.3}],
		"defenses":[], "relations":[]})
	view.build(spec)
	for i in range(10): await process_frame
	print("CAM after build origin=", cam.global_transform.origin)
	var n0: Dictionary = (spec["nodes"] as Array)[0]
	var wp: Vector3 = n0["pos"]
	print("NODE0=", wp, " in front? view_z=", cam.global_transform.affine_inverse() * wp)
	print("GRAPH child count=", view.cube_root.get_child_count() if view.cube_root != null else -1)
	if view.cube_root != null and view.cube_root.get_child_count() > 0:
		var c := view.cube_root.get_child(0) as MultiMeshInstance3D
		print("child0=", c.name, " visible=", c.visible, " layers=", c.layers,
			" aabb=", c.custom_aabb)
		if c.multimesh != null:
			print("  count=", c.multimesh.instance_count,
				" xform0=", c.multimesh.get_instance_transform(0))
	quit(0)
''', encoding="utf-8")

r = subprocess.run([r"D:\saint_ruin\tools\godot\godot_console.exe", "--path",
                    r"D:\shift-pixel\prototype", "--resolution", "900x700",
                    "--script", "res://tests/_diag_3d_cam.gd"],
                   capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=240)
for l in (r.stdout or "").splitlines():
    if l.startswith(("CAM", "NODE0", "GRAPH", "child0", "  count")):
        print(l)
