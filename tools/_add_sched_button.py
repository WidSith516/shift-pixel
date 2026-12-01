from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")
# 在顶部按钮区加一个入口
old = ''' header.add_child(_button("教程",func():guide.restart();_close_modal()))'''
new = ''' header.add_child(_button("排班预览",func():_show_schedule_preview()))
 header.add_child(_button("教程",func():guide.restart();_close_modal()))'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("button added")
else:
    # 试试其它锚点
    import re
    m = re.search(r'header\.add_child\(_button\("教程"[^\n]*\n', src)
    if m:
        src = src[:m.start()] + ' header.add_child(_button("排班预览",func():_show_schedule_preview()))\n' + src[m.start():]
        p.write_text(src, encoding="utf-8")
        print("button inserted via regex")
    else:
        print("ANCHOR NOT FOUND")
