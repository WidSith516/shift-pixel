from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\graybox_3d_view.gd")
lines = p.read_text(encoding="utf-8").split("\n")
lines[316] = "   var h: int = abs((rid+\"_\"+kind+str(i)).hash())"
lines[317] = "   var px: float = rx+0.6+fmod(float(h),maxf(0.1,rw-1.2))"
lines[318] = "   var pz: float = rz+0.6+fmod(float(h/7),maxf(0.1,rd-1.2))"
lines[345] = "  var h: int = abs(str(room.get(\"id\",\"\")).hash())"
p.write_text("\n".join(lines), encoding="utf-8")
print("fixed lines")
