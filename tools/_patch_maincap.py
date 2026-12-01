from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\main_capture.gd")
src = p.read_text(encoding="utf-8")
old = '''	if not target.is_empty() and shell.has_method("_report_view"):
		var panel := _make_panel(shell._report_view(target))
		for i in range(4):
			await process_frame
		await RenderingServer.frame_post_draw
		_emit("report_pair", root.get_texture().get_image())
		panel.queue_free()
		await process_frame'''
new = '''	if not target.is_empty():
		var view_text := ""
		if shell.has_method("_report_view"):
			view_text = shell._report_view(target)
		if view_text == "":
			view_text = "[b]" + str(target.get("source", "")) + "[/b]\\n\\n" + str(target.get("text", ""))
		var panel := _make_panel(view_text)
		for i in range(6):
			await process_frame
		await RenderingServer.frame_post_draw
		_emit("report_pair", root.get_texture().get_image())
		panel.queue_free()
		await process_frame'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("patched")
else:
    print("ANCHOR NOT FOUND")
