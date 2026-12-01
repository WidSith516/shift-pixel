from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\full_demo_render.gd")
src = p.read_text(encoding="utf-8")
old = '''	# 排班预览'''
new = '''	# 协作面板
	sh._show_cooperation()
	for k in range(14):
		await process_frame
	await RenderingServer.frame_post_draw
	_emit("panel_cooperation", root.get_texture().get_image())
	sh._close_modal()
	await process_frame

	# 排班预览'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("coop render added")
else:
    print("NOT FOUND")
