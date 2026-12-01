extends RefCounted
# Project-authored procedural PBR maps; no source-chat art is sampled.
const MAP_ROOT = "res://art/materials/"
var textures: Dictionary = {}
var table: Dictionary = {}

func make() -> Dictionary:
	if not table.is_empty():
		return table
	table["concrete"] = _surface("concrete", Color("b3b1a8"), 1.6)
	# 室内基色改暖中性：原来的冷绿底色是"地牢感"的主要来源
	table["wall"] = _surface("plaster", Color("d6cdbc"), 0.9)
	table["floor"] = _surface("linoleum", Color("c3b39c"), 1.4)
	table["steel"] = _surface("steel", Color("c6cfd0"), 1.0)
	table["paint"] = _surface("painted_steel", Color("b9c4bb"), 1.1)
	table["cloth"] = _surface("cloth", Color("c4bfae"), 3.0)
	table["paper"] = _surface("paper", Color("d3cdbd"), 2.0)
	table["food"] = _surface("paper", Color("c2b49c"), 2.4)
	table["rubber"] = _surface("rubber", Color("8b8f8c"), 2.0)
	table["rust"] = _surface("concrete", Color("a87a60"), 2.0)
	table["skin"] = _surface("plaster", Color("d5b9a4"), 2.5)
	table["dark"] = _surface("painted_steel", Color("6b6d70"), 0.8)
	table["signal"] = _emissive(Color("9ad3bb"), 1.6)
	table["amber"] = _emissive(Color("e8bb7c"), 2.2)
	table["red"] = _emissive(Color("a6675f"), 0.75)
	table["white"] = _emissive(Color("f2ecdc"), 2.2)
	return table

func _tex(name: String) -> Texture2D:
	if not textures.has(name):
		var path := MAP_ROOT + name + ".png"
		var imported: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		if imported != null:
			textures[name] = imported
			return imported
		# Raw-image fallback is for uncached source/dev runs only.
		var image = Image.new()
		var bytes = FileAccess.get_file_as_bytes(path)
		var error_code = image.load_png_from_buffer(bytes)
		if error_code != OK:
			return null
		image.generate_mipmaps()
		textures[name] = ImageTexture.create_from_image(image)
	return textures[name]

func _surface(family: String, tint: Color, scale_value: float) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_texture = _tex(family+"_albedo")
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE*scale_value
	m.uv1_triplanar_sharpness = 6.0
	m.normal_enabled = true
	m.normal_texture = _tex(family+"_normal")
	m.normal_scale = 0.65 if family != "concrete" else 1.0
	m.roughness_texture = _tex(family+"_orm")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = 1.0
	m.metallic_texture = _tex(family+"_orm")
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.metallic = 1.0
	m.ao_enabled = true
	m.ao_texture = _tex(family+"_orm")
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_light_affect = 0.35
	return m

func _emissive(color: Color, strength: float) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color.darkened(0.3)
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.4
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = strength
	m.vertex_color_use_as_albedo = true
	return m
