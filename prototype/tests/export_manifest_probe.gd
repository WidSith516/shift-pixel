extends SceneTree
const GENERATOR=preload("res://room_graph_generator.gd")
func _initialize() -> void:
	var seed=int(OS.get_environment("SHIFT_SEED"))
	var manifest=GENERATOR.new().generate_versioned(seed)
	print("SHIFT_MANIFEST_B64 "+Marshalls.raw_to_base64(GENERATOR.new().canonical_json(manifest).to_utf8_buffer()))
	quit(0)
