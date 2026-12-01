from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\full_demo_render.gd")
src = p.read_text(encoding="utf-8")
if "_show_psyche" not in src:
    old = '''	# 协作面板'''
    new = '''	# 精神分析面板
	sh._show_psyche()
	for k in range(16):
		await process_frame
	await RenderingServer.frame_post_draw
	_emit("panel_psyche", root.get_texture().get_image())
	sh._close_modal()
	await process_frame

	# 协作面板'''
    if old in src:
        src = src.replace(old, new, 1)
        p.write_text(src, encoding="utf-8")
        print("psyche render added")
    else:
        print("NOT FOUND")
else:
    print("already there")
