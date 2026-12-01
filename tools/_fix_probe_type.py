import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_probe.gd")
s = p.read_text(encoding="utf-8")
s = s.replace("\tvar sp := view.camera.unproject_position(crown_world)",
              "\tvar sp: Vector2 = view.camera.unproject_position(crown_world)")
# 顺便把其它可能的推断也显式化
s = s.replace("\tvar hs := _first_root_size(heavy, \"defence\")",
              "\tvar hs: float = _first_root_size(heavy, \"defence\")")
s = s.replace("\tvar ls := _first_root_size(light, \"defence\")",
              "\tvar ls: float = _first_root_size(light, \"defence\")")
p.write_text(s, encoding="utf-8")
print("types explicit")
