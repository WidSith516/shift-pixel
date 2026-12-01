extends Node3D
# CPU-instanced architectural voxels. Material batching keeps draw calls bounded.
var mesh_template: ArrayMesh
var buckets: Dictionary = {}
var materials: Dictionary = {}

func configure(template: ArrayMesh, material_table: Dictionary) -> void:
	mesh_template = template
	materials = material_table

func add_voxel(pos: Vector3, size: Vector3, material_key: String, tint: Color = Color.WHITE) -> void:
	if not buckets.has(material_key):
		buckets[material_key] = []
	var xform = Transform3D(Basis.from_scale(size),pos)
	buckets[material_key].append({"transform":xform,"tint":tint})

## 带旋转的体素（用于倒角、斜边墙段）：basis 里可含绕 Y 的旋转 + 缩放。
func add_voxel_rot(pos: Vector3, size: Vector3, yaw: float, material_key: String,
		tint: Color = Color.WHITE) -> void:
	if not buckets.has(material_key):
		buckets[material_key] = []
	var basis = Basis(Vector3.UP, yaw).scaled(size)
	buckets[material_key].append({"transform":Transform3D(basis, pos), "tint":tint})

func commit() -> void:
	for material_key in buckets:
		var entries: Array = buckets[material_key]
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh_template
		mm.instance_count = entries.size()
		for i in range(entries.size()):
			mm.set_instance_transform(i,entries[i].transform)
			mm.set_instance_color(i,entries[i].tint)
		var node = MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = materials.get(material_key,materials.get("concrete"))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)
