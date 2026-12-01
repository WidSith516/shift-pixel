extends SceneTree
const GEN = preload("res://room_graph_generator_v5.gd")
const VAL = preload("res://room_graph_validator_v5.gd")
func _initialize() -> void:
	var seeds := [20261108, 20261109]
	for seed in seeds:
		var gen = GEN.new()
		var manifest: Dictionary = gen.generate_versioned(seed)
		var val = VAL.new()
		print("PCG_V5_MANIFEST " + JSON.stringify({"seed":seed,"generator":manifest.get("generator_version",""),"schema":manifest.get("schema",""),"diagnostics":val.validate(manifest),"manifest":manifest}))
	quit(0)
