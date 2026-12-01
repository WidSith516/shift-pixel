import pathlib
import subprocess
import re

# 在 3D view 里加诊断输出：材质类型 / 第一个实例色 / 网格是否有 COLOR 层
p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_3d_view.gd")
s = p.read_text(encoding="utf-8")
if "func debug_dump()" not in s:
    s = s.rstrip() + '''


## 诊断：打印材质与实例色，确认颜色链路是否通
func debug_dump() -> void:
	var first_id := ""
	for id in node_nodes:
		first_id = str(id)
		break
	if first_id == "":
		print("DBG no nodes")
		return
	var mmi: MultiMeshInstance3D = node_nodes[first_id]
	var mat: Material = mmi.material_override
	var mm := mmi.multimesh
	print("DBG material=", mat, " is_shader=", mat is ShaderMaterial)
	if mm != null:
		print("DBG use_colors=", mm.use_colors, " count=", mm.instance_count)
		if mm.instance_count > 0:
			print("DBG instance_color0=", mm.get_instance_color(0))
		var m: Mesh = mm.mesh
		if m != null:
			for si in range(m.get_surface_count()):
				var fmt: int = m.surface_get_format(si)
				print("DBG surface", si, " format=", fmt, " has_color=", (fmt & Mesh.ARRAY_FORMAT_COLOR) != 0)
'''
    p.write_text(s, encoding="utf-8")
    print("debug_dump added")

# 在 diag 脚本里调用
probe = pathlib.Path(r"D:\shift-pixel\prototype\tests\_diag_3d_dump.gd")
s2 = probe.read_text(encoding="utf-8")
if "debug_dump" not in s2:
    s2 = s2.replace("	var img: Image = vp.get_texture().get_image()",
                    "	view.debug_dump()\n	var img: Image = vp.get_texture().get_image()")
    probe.write_text(s2, encoding="utf-8")
    print("diag calls debug_dump")

r = subprocess.run([r"D:\saint_ruin\tools\godot\godot_console.exe", "--path",
                    r"D:\shift-pixel\prototype", "--resolution", "1600x1000",
                    "--script", "res://tests/_diag_3d_dump.gd"],
                   capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=240)
lines = [l for l in (r.stdout or "").splitlines() if "DBG" in l]
print("\n".join(lines[:14]))
