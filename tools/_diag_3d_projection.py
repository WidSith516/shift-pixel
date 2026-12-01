import pathlib
import subprocess

# 颜色链路是通的（shader=true, use_colors=true, instance_color 对, 网格有 COLOR 层）。
# 那"只有 rgb(14,17,17)"就说明：**渲染出来的像素大部分不是立方体，而是背景**，
# 只有极少量像素是立方体（纯白那 228 个采样）。也就是相机把立方体拍成了极小的一点。
# 检查：相机距离。extent 用 (hi-lo).length()*0.5，node 分布半径 ~1m → extent~1，
# dist = extent*1.85 ≈ 1.85，但相机还在旧位置 1.85,1.42,2.55 覆盖后又被 _frame_camera 覆盖。
# 打印实际投影尺寸。

probe = pathlib.Path(r"D:\shift-pixel\prototype\tests\_diag_3d_size.gd")
probe.write_text('''extends SceneTree
const LAYOUT = preload("res://psyche_graph_3d.gd")
const VIEW = preload("res://psyche_graph_3d_view.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(0); return
	root.size = Vector2i(900, 640)
	var layout = LAYOUT.new()
	var ev: Array = []
	for i in range(10):
		ev.append({"id": "ev_%d" % i, "dim": i % 4, "weight": 0.7, "age": float(i)/10.0})
	var spec: Dictionary = layout.build({"dimensions":[0.9,0.7,0.8,0.6],"evidence":ev,
		"defenses":[{"id":"d_0","dim":1,"intensity":0.8}],
		"relations":[{"id":"r_0","dim_a":0,"dim_b":2,"weight":0.7}]})
	var vp := SubViewport.new(); vp.size = Vector2i(900,640)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new(); vp.add_child(view)
	await process_frame
	view.build(spec)
	view.autorotate = false
	for i in range(30): await process_frame
	var cam: Camera3D = view.camera
	print("CAM pos=", cam.position, " fov=", cam.fov)
	# 投影第一个节点，看屏幕坐标
	var n0: Dictionary = (spec["nodes"] as Array)[0]
	var wp: Vector3 = n0["pos"]
	var sp := cam.unproject_position(wp)
	print("NODE0 world=", wp, " screen=", sp, " viewport=", vp.size)
	# 投影一个"尺寸 0.1 的立方体角"，估计像素大小
	var mmi: MultiMeshInstance3D = view.node_nodes[str(n0["id"])]
	var size: float = float(mmi.get_meta("size", 0.05))
	var p2 := cam.unproject_position(wp + Vector3(size, 0, 0))
	print("NODE0 size=", size, " edge_px=", abs(p2.x - sp.x))
	quit(0)
''', encoding="utf-8")

r = subprocess.run([r"D:\saint_ruin\tools\godot\godot_console.exe", "--path",
                    r"D:\shift-pixel\prototype", "--resolution", "1600x1000",
                    "--script", "res://tests/_diag_3d_size.gd"],
                   capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=240)
for l in (r.stdout or "").splitlines():
    if l.startswith("CAM") or l.startswith("NODE0"):
        print(l)
