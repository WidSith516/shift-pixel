import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\_diag_3d_dump.gd")
s = p.read_text(encoding="utf-8")
# 把图片以 base64 打到 stdout，由外部解码 —— 避开 user:// 写盘问题
s = s.replace('	img.save_png("user://_diag_3d.png")\n	print("saved, size=", img.get_width(), "x", img.get_height())',
              '\tvar png := img.save_png_to_buffer()\n'
              '\tprint("DIAG3D size=%dx%d bytes=%d" % [img.get_width(), img.get_height(), png.size()])\n'
              '\tprint("PAYLOAD diag3d " + Marshalls.raw_to_base64(png))')
p.write_text(s, encoding="utf-8")
print("diag emits payload")