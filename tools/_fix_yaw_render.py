import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_render.gd")
s = p.read_text(encoding="utf-8")

# yaw 四张字节完全相同 —— 相机没转起来。
# 原因：_apply_camera 里 offset 用 user_yaw，但 yaw_base 是常量 -0.42，
# 四张 ang = 0, .12, .26, -.26 应该产生不同 offset。
# 真正原因：view3.build() 内部会调 _frame_camera → _refresh_camera，
# 之后我又设 user_yaw 并调 _apply_camera —— 应该生效。
# 但文件字节完全相同说明这四张是同一帧复制的：可能 SubViewport 没等到 frame_post_draw。
# 加长等待到 50 帧，并在截图前再 apply 一次。

s = s.replace('''		view3.user_yaw = ang
		view3._apply_camera(view3._cam_center, view3._cam_dist)
		for i in range(35):
			await process_frame
		_emit("yaw_%d" % int(round(ang * 100.0)), vp3.get_texture().get_image())''',
'''		view3.user_yaw = ang
		view3._apply_camera(view3._cam_center, view3._cam_dist)
		for i in range(50):
			await process_frame
		view3._apply_camera(view3._cam_center, view3._cam_dist)
		for i in range(4):
			await process_frame
		_emit("yaw_%d" % int(round(ang * 100.0)), vp3.get_texture().get_image())''')
p.write_text(s, encoding="utf-8")
print("yaw wait extended")
