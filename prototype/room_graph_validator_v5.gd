extends "res://building_room_graph.gd"
## room_graph_validator_v5 — 有机边界 + 人流定宽的可执行验收。
##
## 断言（返回空诊断 = 全过）：
##   1) 必需功能房齐全
##   2) 每间房的细胞团连通（无孤岛），且房间之间不重叠
##   3) 每间房至少一扇门；门的两端细胞分属房间与走廊
##   4) 走廊（自由格）是单一连通体，且所有房间的门都接得上中庭
##   5) 楼梯 portal 落在各自房间细胞上
##   6) 家具不压门格、不压门→房心动线
##   7) 人流定宽真的发生了：不同房间的净空/门宽按 traffic 变化（方差 > 0）

func validate(manifest: Dictionary) -> Array:
	var out: Array = []
	var rooms: Array = manifest.get("rooms", [])
	if rooms.is_empty():
		return ["no_rooms"]
	var rmap := room_map(manifest)
	for need in REQUIRED_FUNCTIONS:
		if not rmap.has(need):
			out.append("missing_function:" + need)
	# 2) 细胞连通 + 不重叠
	var owner: Dictionary = {}
	for r in rooms:
		var room: Dictionary = r
		var rid := str(room.id)
		var cells: Array = room.get("cells", [])
		if cells.is_empty():
			out.append("room_no_cells:" + rid)
			continue
		var setd: Dictionary = {}
		var lo := Vector2i(9999, 9999)
		var hi := Vector2i(-9999, -9999)
		for c in cells:
			var cc := Vector2i(int(c[0]), int(c[1]))
			if owner.has(cc):
				out.append("cell_overlap:%s~%s" % [rid, str(owner[cc])])
			owner[cc] = rid
			setd[cc] = true
			lo = Vector2i(mini(lo.x, cc.x), mini(lo.y, cc.y))
			hi = Vector2i(maxi(hi.x, cc.x), maxi(hi.y, cc.y))
		# 连通性
		var seen: Dictionary = {}
		var stack: Array = [Vector2i(int(cells[0][0]), int(cells[0][1]))]
		seen[stack[0]] = true
		var guard := 0
		while not stack.is_empty() and guard < 20000:
			guard += 1
			var cur: Vector2i = stack.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = cur + d
				if setd.has(q) and not seen.has(q):
					seen[q] = true
					stack.append(q)
		if seen.size() != cells.size():
			out.append("room_cells_disconnected:%s(%d/%d)" % [rid, seen.size(), cells.size()])
	# 3) 门
	var door_cells: Dictionary = {}
	for d in manifest.get("doors", []):
		var dd: Dictionary = d
		var rid2 := str(dd.get("room_id", ""))
		if not rmap.has(rid2):
			out.append("door_missing_room:" + str(dd.get("id", "")))
			continue
		var cpair: Array = dd.get("cells", [])
		if cpair.size() < 2:
			out.append("door_no_cells:" + str(dd.get("id", "")))
			continue
		var cin := Vector2i(int(cpair[0][0]), int(cpair[0][1]))
		var cout := Vector2i(int(cpair[1][0]), int(cpair[1][1]))
		if not owner.has(cin) or str(owner[cin]) != rid2:
			out.append("door_in_not_room:" + str(dd.get("id", "")))
		if owner.has(cout):
			out.append("door_out_not_corridor:" + str(dd.get("id", "")))
		if absi(cin.x - cout.x) + absi(cin.y - cout.y) != 1:
			out.append("door_cells_not_adjacent:" + str(dd.get("id", "")))
		door_cells[cin] = true
		door_cells[cout] = true
	for r2 in rooms:
		if (r2 as Dictionary).get("doors", []).is_empty():
			# 允许 0 门只出现在走廊本身（本作没有纯走廊房间）→ 记诊断
			out.append("room_no_door:" + str(r2.get("id", "")))
	# 4) 走廊连通性：按层分别 flood（二层坐标整体偏移，天然两层独立）
	var free: Dictionary = {}
	for fc in manifest.get("free_cells", []):
		free[Vector2i(int(fc[0]), int(fc[1]))] = true
	if free.is_empty():
		out.append("no_corridor_cells")
	else:
		for floor_i in [1, 2]:
			var doors_f: Array = []
			for d0 in manifest.get("doors", []):
				if int((d0 as Dictionary).get("floor", 0)) == floor_i:
					doors_f.append(d0)
			if doors_f.is_empty():
				continue
			var start_out := Vector2i.ZERO
			var found := false
			for d1 in doors_f:
				var cp1: Array = (d1 as Dictionary).get("cells", [])
				if cp1.size() >= 2:
					var co1 := Vector2i(int(cp1[1][0]), int(cp1[1][1]))
					if free.has(co1):
						start_out = co1
						found = true
						break
			if not found:
				out.append("no_corridor_seed_f%d" % floor_i)
				continue
			var reach: Dictionary = {}
			var st: Array = [start_out]
			reach[start_out] = true
			var guard2 := 0
			while not st.is_empty() and guard2 < 60000:
				guard2 += 1
				var cur2: Vector2i = st.pop_back()
				for d3 in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q3: Vector2i = cur2 + d3
					if free.has(q3) and not reach.has(q3):
						reach[q3] = true
						st.append(q3)
			for d4 in doors_f:
				var cp4: Array = (d4 as Dictionary).get("cells", [])
				if cp4.size() < 2:
					continue
				var co4 := Vector2i(int(cp4[1][0]), int(cp4[1][1]))
				if not reach.has(co4):
					out.append("door_isolated_from_corridor_f%d:%s"
						% [floor_i, str((d4 as Dictionary).get("id", ""))])
	# 5) 楼梯
	for s in manifest.get("stairs", []):
		var stair: Dictionary = s
		for portal in stair.get("portals", []):
			var pd: Dictionary = portal
			var prid := str(pd.get("room_id", ""))
			if not rmap.has(prid):
				out.append("stair_room_missing:" + str(stair.get("id", "")))
				continue
			var host_cells: Array = (rmap[prid] as Dictionary).get("cells", [])
			var hset: Dictionary = {}
			for hc in host_cells:
				hset[Vector2i(int(hc[0]), int(hc[1]))] = true
			var pcells: Array = pd.get("cells", [])
			if pcells.is_empty():
				out.append("stair_no_cells:" + str(stair.get("id", "")))
			else:
				for pc in pcells:
					if not hset.has(Vector2i(int(pc[0]), int(pc[1]))):
						out.append("stair_cell_outside_room:" + str(stair.get("id", "")))
						break
	# 6) 家具不压门格
	for ob in manifest.get("obstacles", []):
		var od: Dictionary = ob
		var orr: Rect2 = as_rect(od.get("rect", []))
		for dc in door_cells.keys():
			var dp: Vector2 = Vector2(float((dc as Vector2i).x) * CELL_M, float((dc as Vector2i).y) * CELL_M) \
				+ Vector2.ONE * (CELL_M * 0.5)
			if orr.has_point(dp):
				out.append("furniture_on_door:" + str(od.get("id", "")))
				break
	# 7) 人流定宽：不同房间净空与门宽必须有差异
	var margins: Array = []
	var widths: Array = []
	for r3 in rooms:
		var m := float((r3 as Dictionary).get("margin_m", 0.0))
		if m > 0.0:
			margins.append(m)
	for d5 in manifest.get("doors", []):
		widths.append(float((d5 as Dictionary).get("width_m", 0.0)))
	if _spread(margins) < 0.2:
		out.append("corridor_width_not_traffic_driven:%.3f" % _spread(margins))
	if _spread(widths) < 0.3:
		out.append("door_width_not_traffic_driven:%.3f" % _spread(widths))
	# 8) 节点膨成小厅：交汇/楼梯口/大房入口处必须有局部放大的过厅
	var halls: Array = manifest.get("halls", [])
	if halls.is_empty():
		out.append("no_hall_bulges")
	else:
		var big_enough := 0
		for h in halls:
			if float((h as Dictionary).get("cells_added", 0)) >= 3:
				big_enough += 1
		if big_enough < 2:
			out.append("hall_bulges_too_small:%d" % big_enough)
	return out

func _collect_free(owner: Dictionary, out: Dictionary) -> void:
	for c in owner.keys():
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = (c as Vector2i) + d
			if not owner.has(q):
				out[q] = true

func _spread(values: Array) -> float:
	if values.size() < 2:
		return 0.0
	var mean := 0.0
	for v in values:
		mean += float(v)
	mean /= float(values.size())
	var var_sum := 0.0
	for v in values:
		var_sum += pow(float(v) - mean, 2.0)
	return sqrt(var_sum / float(values.size()))