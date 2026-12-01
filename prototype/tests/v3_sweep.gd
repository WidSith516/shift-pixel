extends SceneTree
## v3 骨架的多 Seed 属性扫描：结构约束是否在大量 Seed 下稳定成立。
const GEN = preload("res://room_graph_generator_v3.gd")
const VAL = preload("res://room_graph_validator_v3.gd")

const SEED_START := 1000
const SEED_COUNT := 200

var failures: Array = []
var cluster_hist: Dictionary = {}
var tier_stats: Dictionary = {"large": [], "medium": [], "small": []}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var validator = VAL.new()
	var ok := 0
	var two_edge_ok := 0
	for offset in range(SEED_COUNT):
		var seed := SEED_START + offset
		var m: Dictionary = GEN.new().generate_versioned(seed)
		var issues: Array = validator.validate(m)
		if not issues.is_empty():
			failures.append("seed_%d:%s" % [seed, ",".join(issues.slice(0, 4))])
			continue
		ok += 1
		var clusters: Array = m.get("clusters", [])
		var f1 := 0
		for c in clusters:
			if int(c.get("floor", 0)) == 1:
				f1 += 1
		cluster_hist[f1] = int(cluster_hist.get(f1, 0)) + 1
		if bool(m.get("route_summary", {}).get("all_public_rooms_reachable_with_stair_a_closed", false)) \
			and bool(m.get("route_summary", {}).get("all_public_rooms_reachable_with_stair_b_closed", false)):
			two_edge_ok += 1
		for room in m.get("rooms", []):
			if int(room.get("floor", 0)) != 1 or not bool(room.get("major", false)):
				continue
			var area := float(room.get("area_m2", 0.0))
			var tier := ""
			if area >= 58.0 and area <= 102.0:
				tier = "large"
			elif area >= 24.0 and area <= 42.0:
				tier = "medium"
			elif area >= 11.0 and area <= 19.0:
				tier = "small"
			if tier != "":
				tier_stats[tier].append(area)
	var report := {
		"seed_start": SEED_START,
		"seed_count": SEED_COUNT,
		"passed": ok,
		"failed": failures.size(),
		"failures": failures.slice(0, 10),
		"cluster_count_histogram": cluster_hist,
		"two_stair_independence_ok": two_edge_ok,
		"large_area_range": _range(tier_stats.large),
		"medium_area_range": _range(tier_stats.medium),
		"small_area_range": _range(tier_stats.small),
	}
	print("V3_SWEEP_JSON ", JSON.stringify(report))
	print("V3_SWEEP SUMMARY | passed=%d failed=%d clusters=%s" % [ok, failures.size(), str(cluster_hist)])
	quit(0 if failures.is_empty() else 1)

func _range(values: Array) -> Array:
	if values.is_empty():
		return [null, null]
	var lo: float = float(values[0])
	var hi: float = float(values[0])
	for v in values:
		lo = minf(lo, float(v))
		hi = maxf(hi, float(v))
	return [snappedf(lo, 0.1), snappedf(hi, 0.1)]