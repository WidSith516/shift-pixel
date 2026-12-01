extends SceneTree
## 隔离验证：MultiMesh 的实例变换到底能不能写进去。

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var tmpl := BoxMesh.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tmpl
	mm.instance_count = 3
	var basis := Basis.IDENTITY.scaled(Vector3(0.05, 0.05, 0.05))
	for i in range(3):
		mm.set_instance_transform(i, Transform3D(basis, Vector3(i, 0, 0)))
		mm.set_instance_color(i, Color.RED)
	print("A t0=", mm.get_instance_transform(0).basis.get_scale(), " origin=", mm.get_instance_transform(0).origin)

	# 再挂到节点上读回
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	root.add_child(mmi)
	await process_frame
	var back := mmi.multimesh.get_instance_transform(0)
	print("B t0=", back.basis.get_scale(), " origin=", back.origin, " count=", mmi.multimesh.instance_count)

	# 用 voxel_geometry 的模板再试一次
	var FACE := load("res://voxel_geometry.gd")
	var arr: ArrayMesh = FACE.create(0.012)
	var mm2 := MultiMesh.new()
	mm2.transform_format = MultiMesh.TRANSFORM_3D
	mm2.use_colors = true
	mm2.mesh = arr
	mm2.instance_count = 2
	mm2.set_instance_transform(0, Transform3D(basis, Vector3(1, 0, 0)))
	print("C t0=", mm2.get_instance_transform(0).basis.get_scale(), " aabb=", arr.get_aabb())
	print("DONE")
	quit(0)