from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\avatar_render.gd")
src = p.read_text(encoding="utf-8")
old = '''	var roster: Array = f.make_roster(4, 20261108)'''
new = '''	var roster: Array = f.make_roster(8, 20261108)'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("render 8 avatars")
else:
    print("ANCHOR NOT FOUND")
