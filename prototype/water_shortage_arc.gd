extends RefCounted
## Narrative structure only; all quantities and named outcomes come from authoritative state.
const PATH := "res://data/content/water_shortage_arc.json"

static func definition() -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return parsed if parsed is Dictionary else {}

static func beat(scenario_id: String, turn_number: int) -> Dictionary:
	var spec := definition()
	if str(spec.get("scenario_id", "")) != scenario_id:
		return {}
	for raw in spec.get("beats", []):
		var row: Dictionary = raw
		if int(row.get("turn", -1)) == turn_number:
			return row.duplicate(true)
	return {}

static func source_ids(deliveries: Dictionary) -> Array:
	var ids: Array = []
	for raw_id in deliveries:
		if int((deliveries[raw_id] as Dictionary).get("water", 0)) < 1:
			ids.append(str(raw_id))
	return ids
