import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_render.gd")
s = p.read_text(encoding="utf-8")

# 两个问题：
#  1) growth_0/1/2 亮部 0% —— 因为 set_growth 后立刻抓帧，_apply_growth 里
#     把节点缩到 0.1 倍，但相机没重算 → 基本看不见。需要多等几帧让缩放在
#     渲染里稳定（已等 4 帧）；真因是 growth 太低时几乎什么都不画。
#     改进：growth 序列从 0.25 起，且节点最小尺寸不低于 35%（可辨识）。
#  2) yaw 四张一模一样 —— 因为 user_yaw 设了但 _refresh_camera 用的 zoom/dist
#     是 _frame_camera 里算的，rotation 改变了相机位置却可能被同一帧覆盖。
#     改成先 set yaw 再显式调 _apply_camera。

s = s.replace('''		view3.user_yaw = ang
		view3._refresh_camera()''',
'''		view3.user_yaw = ang
		view3._apply_camera(view3._cam_center, view3._cam_dist)''')

s = s.replace("		view2.set_growth(float(i) / 4.0)",
              "		view2.set_growth(0.25 + 0.1875 * float(i))")
p.write_text(s, encoding="utf-8")
print("render script: growth floor + explicit camera")

# 节点最小尺寸抬高，growth 低时仍可辨
p2 = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace("		var s2 := size * (0.10 + 0.90 * local)",
                "		var s2 := size * (0.35 + 0.65 * local)")
p2.write_text(s2, encoding="utf-8")
print("min node size raised to 35%")
