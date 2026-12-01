import pathlib
import subprocess
import re

# 投影是对的：核心节点 33px 宽，坐标在画面内。
# 那问题只可能是：**画面里其他立方体没画出来**（只画了核心，而且渲染成白）。
# 直接采样已知屏幕坐标的颜色（核心在 423,128）。

probe = pathlib.Path(r"D:\shift-pixel\prototype\tests\_diag_3d_pixel.gd")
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
	for i in range(40): await process_frame
	var img: Image = vp.get_texture().get_image()
	# 采样核心与几个节点的投影位置
	var cam: Camera3D = view.camera
	var idx := 0
	for n in spec["nodes"]:
		if idx >= 6: break
		var sp := cam.unproject_position((n as Dictionary)["pos"])
		var x := clampi(int(sp.x), 0, 899)
		var y := clampi(int(sp.y), 0, 639)
		print("PX %s %s screen=(%d,%d) color=%s" % [str((n as Dictionary).get("kind","")),
			str((n as Dictionary).get("id","")), x, y, str(img.get_pixel(x, y))])
		idx += 1
	quit(0)
''', encoding="utf-8")

r = subprocess.run([r"D:\saint_ruin\tools\godot\godot_console.exe", "--path",
                    r"D:\shift-pixel\prototype", "--resolution", "1600x1000",
                    "--script", "res://tests/_diag_3d_pixel.gd"],
                   capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=240)
for l in (r.stdout or "").splitlines():
    if l.startswith("PX"):
        print(l)
