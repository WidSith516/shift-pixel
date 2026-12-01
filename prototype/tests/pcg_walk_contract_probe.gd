extends SceneTree
## 当前版本 PCG 运动契约：出生点、路径点和渲染映射必须落在可行走空间。
const HABITAT = preload("res://pcg_habitat.gd")

var passes := 0
var failures: Array = []
func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("WALK PASS | ", label)
	else:
		failures.append(label)
		printerr("WALK FAIL | ", label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var seeds := [20261108, 918273, 774211, 809117]
	for seed in seeds:
		var h=HABITAT.new()
		check(h.setup(seed), "seed_%d_ready" % seed)
		if not h.ready_ok:continue
		for i in range(8):
			var p:Vector2=h.start_position(i)
			check(h.walkable(p), "seed_%d_spawn_%d_walkable" % [seed,i])
			var w:Dictionary=h.world_of(p)
			check(h.floor_of(p)==int(w.get("floor",0)), "seed_%d_spawn_%d_floor_consistent" % [seed,i])
		var a:Vector2=h.start_position(0)
		var b:Vector2=h.station("archive")
		var path:PackedVector2Array=h.path(a,b)
		if not path.is_empty():
			var safe:=true
			for point in path:
				if not h.walkable(point):safe=false
			check(safe, "seed_%d_archive_path_only_walkable" % seed)
		var stairs=h.stair_at(a,999.0)
		if not stairs.is_empty():
			var p1:Vector2=stairs.get("pos",Vector2.ZERO)
			var p2:Vector2=stairs.get("partner",Vector2.ZERO)
			var bridge:Dictionary=h.world_of(p1.lerp(p2,0.5))
			check(bridge.has("pos") and float((bridge.pos as Vector3).y)>=0.0, "seed_%d_bridge_has_continuous_world_mapping" % seed)
	print("WALK SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
