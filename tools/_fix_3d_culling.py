import pathlib
import subprocess

# 已知：投影坐标正确、材质是 shader、实例色正确，但采样点全是黑。
# 说明立方体**没有画出来**，或者是被裁掉了。
# 关键疑点：cull_back + 相机可能在某些立方体内部？不，距离 2m。
# 另一个可能：MultiMesh 的 AABB 未更新，被视锥剔除（frustum culling）。
# MultiMesh 默认使用 mesh 的 aabb，但实例位置散布在 ~2m 范围，
# 剔除框只覆盖原点附近 → 大部分实例被判为不可见。
# 解决：关闭剔除 custom_aabb 覆盖全部范围。

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_3d_view.gd")
s = p.read_text(encoding="utf-8")

# 在 _make_cube_instance / _make_link 里设置 custom_aabb
old = '''	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _cube_material()
	mmi.set_meta("base_pos", pos)
	mmi.set_meta("size", size)
	return mmi'''
new = '''	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _cube_material()
	mmi.set_meta("base_pos", pos)
	mmi.set_meta("size", size)
	# MultiMesh 的 AABB 默认取网格自身（原点附近），实例一分散就被视锥剔除掉。
	# 给一个大包围盒兜住所有实例，否则画面上什么都看不到。
	mmi.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	mmi.extra_cull_margin = 2.0
	return mmi'''
assert old in s
s = s.replace(old, new, 1)

old2 = '''	mmi.set_meta("points", points)
	mmi.set_meta("cube_size", cube_size)
	return mmi'''
new2 = '''	mmi.set_meta("points", points)
	mmi.set_meta("cube_size", cube_size)
	mmi.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	mmi.extra_cull_margin = 2.0
	return mmi'''
assert old2 in s
s = s.replace(old2, new2, 1)

p.write_text(s, encoding="utf-8")
print("custom_aabb applied to all multimesh instances")

r = subprocess.run([r"D:\saint_ruin\tools\godot\godot_console.exe", "--path",
                    r"D:\shift-pixel\prototype", "--resolution", "1600x1000",
                    "--script", "res://tests/_diag_3d_pixel.gd"],
                   capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=240)
for l in (r.stdout or "").splitlines():
    if l.startswith("PX"):
        print(l)
