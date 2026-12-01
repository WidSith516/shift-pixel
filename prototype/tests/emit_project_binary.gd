extends SceneTree
# Serialize the plain-text project settings as Godot ECFG without an editor
# import step. Packaging below still uses the unmodified official runtime.
func _initialize() -> void:
	var cfg=ConfigFile.new()
	if cfg.load("res://project.godot")!=OK:
		quit(1)
		return
	var properties=[]
	for section in cfg.get_sections():
		if section.is_empty():continue
		for key in cfg.get_section_keys(section):
			properties.append({"name":section+"/"+key,"value":cfg.get_value(section,key)})
	var out="ECFG".to_utf8_buffer()
	out.append_array(_u32(properties.size()))
	for prop in properties:
		var name_bytes=str(prop.name).to_utf8_buffer()
		var value_bytes=var_to_bytes(prop.value)
		out.append_array(_u32(name_bytes.size()))
		out.append_array(name_bytes)
		out.append_array(_u32(value_bytes.size()))
		out.append_array(value_bytes)
	print("PROJECT_ECFG "+Marshalls.raw_to_base64(out))
	quit(0)
func _u32(n:int) -> PackedByteArray:
	var a=PackedByteArray()
	a.resize(4)
	a.encode_u32(0,n)
	return a
