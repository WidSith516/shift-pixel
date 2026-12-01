import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\entry_capture.gd")
s = p.read_text(encoding="utf-8")

# 换掉 frame_post_draw 后，第一张会在"首帧还没画"时抓，得到纯色图（colors=1）。
# 这里给每次抓图前足够的帧数，并且首张多等几帧。
old = '''	root.add_child(title)
	await process_frame
	_emit("title", _grab())'''
new = '''	root.add_child(title)
	for i in range(10):
		await process_frame
	_emit("title", _grab())'''
assert old in s
s = s.replace(old, new, 1)

old2 = '''	title._on_pick(scenarios[0])
	await process_frame
	_emit("title_selected", _grab())'''
new2 = '''	title._on_pick(scenarios[0])
	for i in range(6):
		await process_frame
	_emit("title_selected", _grab())'''
assert old2 in s
s = s.replace(old2, new2, 1)

old3 = '''	# 2b. 直接抓预览视口本身
	await process_frame
	_emit("preview_viewport", _grab_viewport(creator))'''
new3 = '''	# 2b. 直接抓预览视口本身（SubViewport 自己也要画过几帧才有内容）
	for i in range(8):
		await process_frame
	_emit("preview_viewport", _grab_viewport(creator))'''
assert old3 in s
s = s.replace(old3, new3, 1)

p.write_text(s, encoding="utf-8")
print("entry_capture: waits lengthened")