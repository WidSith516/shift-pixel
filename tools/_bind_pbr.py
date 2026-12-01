from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\graybox_3d_view.gd")
src = p.read_text(encoding="utf-8")

old = ''' for key in ["floor","wall","trim","public","permission","restricted","private","threshold","corridor","stair","door","route","observer","buffer","cap_public","cap_permission","cap_private","cap_threshold"]:
  var mat=StandardMaterial3D.new()
  mat.albedo_color=Color(ROOM_COLORS.get(key,"#768884")) if ROOM_COLORS.has(key) else _palette_color(key)
  if key in ["route","observer","cap_public","cap_permission","cap_private","cap_threshold"]:mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  palette[key]=mat
 _update_camera()'''
new = ''' # PBR：建筑类用程序化贴图，覆盖层保持纯色无光照
 var matlib=preload("res://material_library.gd").new()
 var pbr=matlib.make()
 var pbr_for={"floor":"linoleum","wall":"plaster","trim":"concrete","corridor":"linoleum","stair":"steel","door":"painted_steel","buffer":"concrete"}
 for key in ["floor","wall","trim","public","permission","restricted","private","threshold","corridor","stair","door","route","observer","buffer","cap_public","cap_permission","cap_private","cap_threshold"]:
  var mat:StandardMaterial3D
  if pbr_for.has(key) and pbr.has(str(pbr_for[key])):
   # 复用程序化 PBR 材质，但改 tint 以区分功能
   mat=(pbr[str(pbr_for[key])] as StandardMaterial3D).duplicate()
   var base:=Color(ROOM_COLORS.get(key,"#768884")) if ROOM_COLORS.has(key) else _palette_color(key)
   mat.albedo_color=base
  else:
   mat=StandardMaterial3D.new()
   mat.albedo_color=Color(ROOM_COLORS.get(key,"#768884")) if ROOM_COLORS.has(key) else _palette_color(key)
  if key in ["route","observer","cap_public","cap_permission","cap_private","cap_threshold"]:
   mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  palette[key]=mat
 _update_camera()'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("PBR bound")
else:
    print("ANCHOR NOT FOUND")
