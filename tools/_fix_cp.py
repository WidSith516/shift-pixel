from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\collection_panel.gd")
src = p.read_text(encoding="utf-8")
old = '''	_result_rt.text = "\\n".join(lines)
	collection_done.emit(result)
	_refresh_plan()'''
new = '''	# 先刷新计划（会清空结果区），再写结果，否则结果被覆盖
	collection_done.emit(result)
	_refresh_plan()
	_result_rt.text = "\\n".join(lines)'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("fixed order")
else:
    print("ANCHOR NOT FOUND")
