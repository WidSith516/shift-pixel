from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\graybox_3d_view.gd")
lines = p.read_text(encoding="utf-8").split("\n")
out = []
for i, l in enumerate(lines):
    if i == 346:  # "var room_h: int = ..."
        out.append("  var y: float = float(fl-1)*float(manifest.get(\"shell\",{}).get(\"floor_height_m\",3.6))")
        out.append(l)
        continue
    if i == 347:  # 旧的 var h:= ...
        continue
    out.append(l)
p.write_text("\n".join(out), encoding="utf-8")
print("fixed")
