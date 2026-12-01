extends "res://building_room_graph.gd"
## room_graph_validator_v4 — 自由生长布局的连通性三重验证。
## 用户要求：布局自由，但连通性必须保证。这里把"保证"写成可执行的断言：
##   1) 门图 BFS：从中庭出发，经门与楼梯到达所有房间（含二层私室）
##   2) 寻路网格：每层 build_grid 后，中庭/楼梯口到每个房间中心真实可走
##   3) 几何：同层房间不重叠、门在共享边上、楼梯口在房间内、家具不堵门堵心
## 返回诊断数组；空数组 = 全部通过。

func validate(manifest: Dictionary) -> Array:
	var out: Array = []
	var rooms: Array = manifest.get("rooms", [])
	if rooms.is_empty():
		return ["no_rooms"]
	var rmap := room_map(manifest)
	# 0) 必需功能房齐全
	for need in REQUIRED_FUNCTIONS:
		if not rmap.has(need):
			out.append("missing_function:" + need)
	# 1) 同层不重叠
	for i in range(rooms.size()):
		for j in range(i + 1, rooms.size()):
			var ra: Rect2 = as_rect((rooms[i] as Dictionary).get("rect", []))
			var rb: Rect2 = as_rect((rooms[j] as Dictionary).get("rect", []))
			if int(rooms[i].get("floor", 0)) == int(rooms[j].get("floor", 0)) \
					and positive_overlap(ra.grow(-0.01), rb.grow(-0.01)):
				out.append("overlap:%s~%s" % [str(rooms[i].get("id", "")), str(rooms[j].get("id", ""))])
	# 2) 门必须连接两个真实房间且有共享边
	for d in manifest.get("doors", []):
		var door: Dictionary = d
		var a := str(door.get("room_id", ""))
		var b := str(door.get("a", ""))
		if not rmap.has(a) or not rmap.has(b):
			out.append("door_missing_room:" + str(door.get("id", "")))
			continue
		var ra2: Rect2 = as_rect((rmap[a] as Dictionary).get("rect", []))
		var rb2: Rect2 = as_rect((rmap[b] as Dictionary).get("rect", []))
		if _contact_len(ra2, rb2) < 1.0:
			out.append("door_no_shared_edge:" + str(door.get("id", "")))
	# 3) 楼梯：portal 必须落在各自房间内
	for s in manifest.get("stairs", []):
		var stair: Dictionary = s
		for portal in stair.get("portals", []):
			var pr: Dictionary = portal
			var rid := str(pr.get("room_id", ""))
			if not rmap.has(rid):
				out.append("stair_portal_missing_room:" + str(stair.get("id", "")))
				continue
			var host: Rect2 = as_rect((rmap[rid] as Dictionary).get("rect", []))
			if not contains_rect(host, as_rect(pr.get("rect", []))):
				out.append("stair_portal_outside_room:" + str(stair.get("id", "")))
	# 4) 门图 BFS（房间节点 + 门边 + 楼梯边）：所有房间从中庭可达
	var adj: Dictionary = {}
	for rid in rmap:
		adj[rid] = []
	for d in manifest.get("doors", []):
		var dd: Dictionary = d
		var a2 := str(dd.get("room_id", ""))
		var b2 := str(dd.get("a", ""))
		if adj.has(a2) and adj.has(b2):
			adj[a2].append(b2)
			adj[b2].append(a2)
	for s in manifest.get("stairs", []):
		var st: Dictionary = s
		var ids: Array = []
		for portal in st.get("portals", []):
			ids.append(str((portal as Dictionary).get("room_id", "")))
		if ids.size() == 2 and adj.has(ids[0]) and adj.has(ids[1]):
			adj[ids[0]].append(ids[1])
			adj[ids[1]].append(ids[0])
	if rmap.has("common_court"):
		var seen: Dictionary = {"common_court": true}
		var queue: Array = ["common_court"]
		var head := 0
		while head < queue.size():
			var cur := str(queue[head])
			head += 1
			for nxt in adj.get(cur, []):
				if not seen.has(nxt):
					seen[nxt] = true
					queue.append(nxt)
		for rid in rmap:
			if not seen.has(rid):
				out.append("unreachable_room:" + str(rid))
	# 5) 寻路网格：每层从"任意楼梯厅/中庭"到每个房间中心可走。
	#    二层允许是多个岛（岛之间经一层+楼梯连通，BFS 已验证）——多起点判定。
	for floor_index in [1, 2]:
		var grid := build_grid(manifest, floor_index, "all", ["*"])
		var origins: Array = []
		if floor_index == 1:
			if rmap.has("common_court"):
				origins.append("common_court")
		else:
			for s in manifest.get("stairs", []):
				for portal in (s as Dictionary).get("portals", []):
					if int((portal as Dictionary).get("floor", 0)) == 2:
						origins.append(str((portal as Dictionary).get("room_id", "")))
		if origins.is_empty():
			out.append("grid_origin_missing_f%d" % floor_index)
			continue
		var ocenters: Array = []
		for o in origins:
			ocenters.append(as_rect((rmap[o] as Dictionary).get("rect", [])).get_center())
		for rid in rmap:
			var room: Dictionary = rmap[rid]
			if int(room.get("floor", 0)) != floor_index:
				continue
			var rrect: Rect2 = as_rect(room.get("rect", []))
			var any_ok := false
			for oc in ocenters:
				if (oc as Vector2).distance_to(rrect.get_center()) < 0.01:
					any_ok = true
					break
				var p := grid_path(grid, oc, rrect.get_center())
				if p.size() >= 2:
					any_ok = true
					break
			if not any_ok:
				out.append("grid_unreachable_f%d:%s" % [floor_index, str(rid)])
	# 6) 家具障碍不堵门、不堵楼梯口
	for ob in manifest.get("obstacles", []):
		var obr: Rect2 = as_rect((ob as Dictionary).get("rect", []))
		var ofloor := int((ob as Dictionary).get("floor", 0))
		for d in manifest.get("doors", []):
			var dd2: Dictionary = d
			if int(dd2.get("floor", 0)) != ofloor:
				continue
			if positive_overlap(obr, as_rect(dd2.get("rect", []))):
				out.append("obstacle_blocks_door:" + str((ob as Dictionary).get("id", "")))
				break
		for s in manifest.get("stairs", []):
			for portal in (s as Dictionary).get("portals", []):
				var pd: Dictionary = portal
				if int(pd.get("floor", 0)) != ofloor:
					continue
				if positive_overlap(obr, as_rect(pd.get("rect", []))):
					out.append("obstacle_blocks_stair:" + str((ob as Dictionary).get("id", "")))
	return out

func _contact_len(a: Rect2, b: Rect2) -> float:
	var touch_x := absf(a.end.x - b.position.x) < 0.01 or absf(b.end.x - a.position.x) < 0.01
	var touch_z := absf(a.end.y - b.position.y) < 0.01 or absf(b.end.y - a.position.y) < 0.01
	if touch_x and not touch_z:
		return maxf(0.0, minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y))
	if touch_z and not touch_x:
		return maxf(0.0, minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x))
	if touch_x and touch_z:
		return 0.0
	return 0.0
