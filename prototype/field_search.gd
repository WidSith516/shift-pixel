extends RefCounted
## 公共区后勤搜查。manifest 存密封内容；玩家页面只使用 public_rows。
const RES = preload("res://resource_system.gd")

static func public_rows(manifest: Dictionary, recovered: Dictionary, locks: Dictionary) -> Array:
	var out: Array = []
	for point in manifest.get("content_layer", {}).get("search_points", []):
		var spec := lookup(manifest, str(point.get("id", "")))
		if spec.is_empty():
			continue
		var room: Dictionary = spec.room
		out.append({"id":str(point.id), "room_id":str(room.id), "label":str(room.label),
			"floor":int(room.floor), "hours":int(spec.container.search_hours), "access":str(room.privacy),
			"recovered":recovered.has(str(point.id)), "locked":locks.has(str(room.id))})
	return out

static func lookup(manifest: Dictionary, point_id: String) -> Dictionary:
	var layer: Dictionary = manifest.get("content_layer", {})
	var point: Dictionary = {}
	var container: Dictionary = {}
	var room: Dictionary = {}
	var receiving: Dictionary = {}
	for p in layer.get("search_points", []):
		if str(p.get("id", "")) == point_id:
			point = p
			break
	if point.is_empty():
		return {}
	for c in layer.get("containers", []):
		if str(c.get("id", "")) == str(point.get("container_id", "")) and str(c.get("room_id", "")) == str(point.get("room_id", "")):
			container = c
			break
	var supply: Dictionary = container.get("supply", {})
	var kind := str(supply.get("kind", ""))
	var amount := int(supply.get("amount", 0))
	if not RES.ITEM_MASS.has(kind) or amount <= 0 or float(RES.ITEM_MASS[kind]) * amount > 8.0:
		return {}
	for r in manifest.get("rooms", []):
		if str(r.get("privacy", "")) not in ["public", "permission"]:
			continue
		if str(r.id) == str(point.get("room_id", "")):
			room = r
		if str(r.get("archetype", "")) == "storage":
			receiving = r
	if room.is_empty() or receiving.is_empty():
		return {}
	return {"point":point, "container":container, "room":room, "receiving":receiving}

static func route(layout, spec: Dictionary, origin: Vector2) -> Dictionary:
	if spec.is_empty() or layout == null or not layout.has_method("content_target"):
		return {"reason":"missing_anchor"}
	if layout.is_room_locked(str(spec.room.id)) or layout.is_room_locked(str(spec.receiving.id)):
		return {"reason":"room_locked"}
	var target: Vector2 = layout.content_target(str(spec.room.id), spec.point.position)
	# 收货点在储物间内。若搜查点也在此房间，仍需核验同一地面到达。
	var drop: Vector2 = layout.content_target(str(spec.receiving.id), spec.receiving.position)
	if not target.is_finite() or not drop.is_finite():
		return {"reason":"missing_anchor"}
	var outbound: PackedVector2Array = layout.path(origin, target)
	if outbound.is_empty():
		return {"reason":"no_outbound"}
	var inbound: PackedVector2Array = layout.path(target, drop)
	if inbound.is_empty():
		return {"reason":"no_return"}
	return {"reason":"", "outbound":outbound, "inbound":inbound, "target":target, "drop":drop,
		"distance_m":_distance(outbound) + _distance(inbound) + origin.distance_to(outbound[0])}

static func _distance(path: PackedVector2Array) -> float:
	var metres := 0.0
	for i in range(1, path.size()):
		metres += path[i - 1].distance_to(path[i])
	return metres

static func receipt_text(reason: String) -> String:
	return str({"room_locked":"搜查点或收货点门禁关闭", "missing_anchor":"找不到合法落点",
		"no_outbound":"无法抵达搜查点", "no_return":"没有通往收货点的合法路线",
		"interrupted":"在段末前未完成搜查与交接", "cargo_not_delivered":"已查找，但未在段末前交接；没有入库",
		"not_attempted":"居民未执行这项搜查安排", "storage_unavailable":"交接时收货点不可用"}.get(reason, "没有完成交接"))
