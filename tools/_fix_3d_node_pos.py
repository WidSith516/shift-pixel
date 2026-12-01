import pathlib

# 关键发现：N_core 的 xform0 是缩放到 0.052 的立方体，位置在原点 (0,0,0)，
# 但节点的世界坐标应该是 (0, 0.78, 0)。说明：
#   节点的 MultiMesh 实例 transform 用的是 **局部坐标**，
#   而 cube_root 没有把节点位置带进去 —— 也就是说所有立方体都堆在原点！
# 原因：_make_cube_instance(pos=Vector3.ZERO) 被调用时传的是 ZERO，
#      节点位置存在 meta 里，靠 _apply_growth 才写回 transform。
#      而 _apply_growth 用的是 base_pos（meta），应该没问题……
# 真正的问题：build() 里调用 _make_cube_instance(Vector3.ZERO, size, col)
# 之后没有把 pos 记进 base_pos！看代码：set_meta("base_pos", pos) 里 pos 是 ZERO。

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_3d_view.gd")
s = p.read_text(encoding="utf-8")

old = '''		var mmi := _make_cube_instance(Vector3.ZERO, size, col)
		mmi.name = "N_" + str(nd.get("id", ""))'''
new = '''		# 传真实世界坐标，否则所有立方体都堆在原点
		var mmi := _make_cube_instance((nd.get("pos", Vector3.ZERO) as Vector3), size, col)
		mmi.name = "N_" + str(nd.get("id", ""))'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("node positions now passed to multimesh")

p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\_diag_3d_pixel.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace("for i in range(40): await process_frame", "for i in range(40): await process_frame")
p2.write_text(s2, encoding="utf-8")
print("done")
