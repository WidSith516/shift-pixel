extends SceneTree
## pcg_habitat_probe — PCG 建筑接入游戏侧的适配器验证（headless）。
## 断言：
##  1. setup 成功（种子重试后零诊断）
##  2. 全部 10 个岗位点可走
##  3. 每个出生点 → 每个岗位存在真实网格路径（含跨层：出生二层卧室→一层岗位经楼梯桥）
##  4. rest 岗位在二层（world_of y=3.6），social 在一层
##  5. 6 个区都有 safe_points；区中心可走
##  6. world_of 把二层虚拟坐标映射回真实叠层
##  7. 同种子两次 setup 网格一致（确定性）

const HAB = preload("res://pcg_habitat.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("PH PASS | ", label)
	else:
		failures.append(label)
		printerr("PH FAIL | ", label)

func _initialize() -> void:
	run()

func run() -> void:
	var h = HAB.new()
	check(h.setup(20261112), "setup_ok")
	if not h.ready_ok:
		print("PH SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(1)
		return
	# 1) 岗位点可走
	var st_ok := true
	var keys: Array = ["rest", "ration", "water", "maintenance", "archive", "care",
		"liaison", "social", "appeal", "isolation"]
	for k in keys:
		var p: Vector2 = h.station(k)
		if not h.walkable(p):
			st_ok = false
	check(st_ok, "all_stations_walkable")
	# 2) 出生点 → 每个岗位都有路径（跨层可达性）
	var route_ok := true
	var fail_label := ""
	for i in range(8):
		var sp: Vector2 = h.start_position(i)
		for k in keys:
			var tp: Vector2 = h.station(k)
			var pth: PackedVector2Array = h.path(sp, tp)
			if pth.size() < 2:
				route_ok = false
				fail_label = "i%d:%s" % [i, k]
	check(route_ok, "spawn_to_all_stations_routable%s" % ("" if route_ok else " " + fail_label))
	# 3) rest 在二层、social 在一层
	check(h.floor_of(h.station("rest")) == 2, "rest_is_floor2")
	check(h.floor_of(h.station("social")) == 1, "social_is_floor1")
	check(h.zone_at(h.station("rest")) == 0, "rest_zone0")
	check(h.zone_at(h.station("social")) == 5, "social_zone5")
	# 4) 六区 safe_points 齐全、区中心可走
	var zones_ok := true
	for z in range(6):
		if h.safe_points(z).is_empty() or not h.walkable(h.zone_center(z)):
			zones_ok = false
	check(zones_ok, "six_zones_serviced")
	# 4b. 越界点必须判不可走（walkable 的近邻容差不能吞掉界外）
	check(not h.walkable(Vector2(-999.0, -999.0)), "out_of_bounds_not_walkable")
	# 5) world_of 映射
	var w2: Dictionary = h.world_of(h.station("rest"))
	check(int(w2.floor) == 2 and absf((w2.pos as Vector3).y - 3.6) < 0.01, "world_of_floor2_y")
	var w1: Dictionary = h.world_of(h.station("social"))
	check(int(w1.floor) == 1 and absf((w1.pos as Vector3).y) < 0.01, "world_of_floor1_y")
	# 真实 xz 不该漂到 +60
	check(absf((w2.pos as Vector3).x) < 40.0, "floor2_unoffset")
	# 4c. 分层隔离 + 楼梯联通：跨层路径必须经过楼梯桥接格；
	#     楼梯口查询能给出另一层落点（交互"上下层"依赖它）
	var stair_pt: Vector2 = h.stairs_v[0].p1
	var q: Dictionary = h.stair_at(stair_pt, 2.0)
	check(not q.is_empty() and q.has("partner"), "stair_portal_query")
	var cross: PackedVector2Array = h.path(h.start_position(0), h.station("isolation"))
	check(cross.size() > 0 and h._crosses_stair(cross), "cross_floor_path_uses_stairs")
	# 同层路径不需要楼梯：一层内两岗位可达且不要求楼梯
	var same: PackedVector2Array = h.path(h.station("social"), h.station("archive"))
	check(same.size() > 0, "same_floor_path_ok")
	# 6) 确定性
	var open_a := 0
	for x in range(h.grid.region.size.x):
		for y in range(h.grid.region.size.y):
			if not h.grid.is_point_solid(Vector2i(x, y)):
				open_a += 1
	var h2 = HAB.new()
	h2.setup(20261112)
	var open_b := 0
	for x in range(h2.grid.region.size.x):
		for y in range(h2.grid.region.size.y):
			if not h2.grid.is_point_solid(Vector2i(x, y)):
				open_b += 1
	check(open_a == open_b and open_a > 1500, "deterministic_grid:%d" % open_a)
	print("PH SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("PH FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
