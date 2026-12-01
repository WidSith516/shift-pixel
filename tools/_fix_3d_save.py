import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\_diag_3d_dump.gd")
s = p.read_text(encoding="utf-8")
s = s.replace('img.save_png("D:/shift-pixel/deliverables/_diag_3d.png")',
              'img.save_png("user://_diag_3d.png")')
p.write_text(s, encoding="utf-8")
print("save path = user://_diag_3d.png")