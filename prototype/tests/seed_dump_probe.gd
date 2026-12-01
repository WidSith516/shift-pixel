extends SceneTree
const GENERATOR=preload("res://room_graph_generator.gd")
func _initialize() -> void:
	var seeds=[20261108,424242,1,2]
	var out=[]
	for s in seeds:
		var m=GENERATOR.new().generate_versioned(int(s))
		out.append(m)
	print("MANIFESTS_B64 "+Marshalls.raw_to_base64(JSON.stringify(out).to_utf8_buffer()))
	quit(0)
