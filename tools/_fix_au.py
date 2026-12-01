import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\_diag_array_uniform.gd")
s = p.read_text(encoding="utf-8")
s = s.replace('\tvar g := mat.get_shader_parameter("nodes")', '\tvar g = mat.get_shader_parameter("nodes")')
s = s.replace('\tvar h := mat.get_shader_parameter("links")', '\tvar h = mat.get_shader_parameter("links")')
p.write_text(s, encoding="utf-8")
print("typed fix applied")