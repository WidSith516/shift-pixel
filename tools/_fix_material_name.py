import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_fractal_view.gd")
s = p.read_text(encoding="utf-8")

# Control 已经有 material 属性（CanvasItem.material），不能重名。
s = s.replace("var material: ShaderMaterial", "var shader_material: ShaderMaterial")
s = s.replace("	material = ShaderMaterial.new()\n	material.shader = shader", "	shader_material = ShaderMaterial.new()\n	shader_material.shader = shader")
s = s.replace("	_rect.material = material", "	_rect.material = shader_material")
s = s.replace("	if material == null:\n		return\n	frag_level", "	if shader_material == null:\n		return\n	frag_level")
s = s.replace("	material.set_shader_parameter(", "	shader_material.set_shader_parameter(")
s = s.replace("	return material != null and material.shader != null", "	return shader_material != null and shader_material.shader != null")

p.write_text(s, encoding="utf-8")
print("fractal view: material renamed to shader_material")