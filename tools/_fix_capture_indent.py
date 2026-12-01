import pathlib
import re

root = pathlib.Path(r"D:\shift-pixel\prototype\tests")

# 上一步替换把缩进搞坏了：`await process_frame\n\tawait process_frame` 在两层缩进处
# 第二行只缩进一级，导致 "Expected statement, found Indent"。
# 这里按每行原始缩进整体重写这一小段，而不是再做字符串拼接。
p = root / "ui_tabs_render.gd"
s = p.read_text(encoding="utf-8")

old = """	for i in range(tabs.get_tab_count()):
		tabs.current_tab = i
		for k in range(6):
			await process_frame
		await process_frame
	await process_frame
		var img: Image = root.get_texture().get_image()"""
new = """	for i in range(tabs.get_tab_count()):
		tabs.current_tab = i
		for k in range(8):
			await process_frame
		var img: Image = root.get_texture().get_image()"""
assert old in s, "tabs block not found"
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("ui_tabs_render fixed")

# 其它脚本同样可能被搞坏，逐个检查缩进是否成对
for name in ["entry_capture.gd", "full_demo_render.gd", "main_capture.gd",
             "avatar_render.gd", "ui_capture.gd", "visual_capture.gd"]:
    q = root / name
    if not q.exists():
        continue
    t = q.read_text(encoding="utf-8")
    fixed = t.replace("await process_frame\n\tawait process_frame", "await process_frame")
    # 再补一次：二级缩进的情况
    fixed = re.sub(r"(\n(\t+)await process_frame)\n\t+await process_frame", r"\1", fixed)
    if fixed != t:
        q.write_text(fixed, encoding="utf-8")
        print("cleaned", name)