from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\graybox_3d_view.gd")
lines = p.read_text(encoding="utf-8").split("\n")
# 第 347 行（index 346）的 h 改名
for i in range(340, 360):
    if "var h: int = abs(str(room.get" in lines[i]:
        lines[i] = lines[i].replace("var h: int", "var room_h: int")
    if "h%61" in lines[i]:
        lines[i] = lines[i].replace("h%61", "room_h%61")
    if "h%53" in lines[i]:
        lines[i] = lines[i].replace("h%53", "room_h%53")
p.write_text("\n".join(lines), encoding="utf-8")
print("renamed")
