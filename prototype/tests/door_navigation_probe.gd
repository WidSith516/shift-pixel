extends SceneTree
## 门禁导航探针：锁定一个实际房间必须阻断跨门路径，解除后恢复可达。
const HABITAT = preload("res://pcg_habitat.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("DOOR PASS | ", label)
	else:
		failures.append(label)
		printerr("DOOR FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var habitat = HABITAT.new()
	check(habitat.setup(20261108), "habitat_valid")
	var chosen: Dictionary = {}
	var other: Dictionary = {}
	for room in habitat.rooms_virtual:
		if chosen.is_empty() and str(room.get("privacy", "")) in ["permission", "private"]:
			chosen = room
		elif not chosen.is_empty() and str(room.get("id", "")) != str(chosen.get("id", "")):
			other = room
			break
	if chosen.is_empty():
		for room2 in habitat.rooms_virtual:
			if other.is_empty():
				chosen = room2
			elif str(room2.get("id", "")) != str(chosen.get("id", "")):
				other = room2
				break
	check(not chosen.is_empty() and not other.is_empty(), "two_rooms_available")
	if chosen.is_empty() or other.is_empty():
		quit(1)
		return
	var a: Vector2 = (chosen.get("rect_v", Rect2()) as Rect2).get_center()
	var b: Vector2 = (other.get("rect_v", Rect2()) as Rect2).get_center()
	var open_path: PackedVector2Array = habitat.path(a, b)
	check(not open_path.is_empty(), "open_rooms_connected")
	habitat.set_room_locked(str(chosen.id), true)
	check(habitat.is_room_locked(str(chosen.id)), "room_lock_state_set")
	var locked_path: PackedVector2Array = habitat.path(a, b)
	check(locked_path.is_empty(), "locked_room_blocks_crossing_path")
	var inside_path: PackedVector2Array = habitat.path(a, a + Vector2(0.2, 0.0))
	check(not inside_path.is_empty(), "locked_room_allows_internal_movement")
	habitat.set_room_locked(str(chosen.id), false)
	check(not habitat.path(a, b).is_empty(), "unlock_restores_route")
	print("DOOR SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
