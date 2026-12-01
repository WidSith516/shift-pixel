from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\graybox_3d_view.gd")
src = p.read_text(encoding="utf-8")
# 修所有 := 从 Variant 推断的问题
fixes = [
 ('  var kinds:Array=kinds_by_room.get(rid,[])', '  var kinds: Array = kinds_by_room.get(rid, [])'),
 ('   var kind:=str(kinds[i])', '   var kind: String = str(kinds[i])'),
 ('   var parts:Array=_prop_parts(LIB,kind,h)', '   var parts: Array = _prop_parts(LIB,kind,h)'),
 ('   var lamp:Array=LIB.ceiling_lamp(h%61,0.25)', '   var lamp: Array = LIB.ceiling_lamp(h%61,0.25)'),
 ('   var df:Array=LIB.door_frame(1.0,2.1,0.12,h%53,0.45)', '   var df: Array = LIB.door_frame(1.0,2.1,0.12,h%53,0.45)'),
]
for a,b in fixes:
    if a in src:
        src = src.replace(a,b,1)
p.write_text(src, encoding="utf-8")
print("fixed")
