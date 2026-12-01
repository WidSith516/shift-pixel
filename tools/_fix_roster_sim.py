import pathlib

# ── 1. balance.json：把人数写进配置，而不是散在代码里的 6 ──
b = pathlib.Path(r"D:\shift-pixel\prototype\data\balance.json")
import json
cfg = json.loads(b.read_text(encoding="utf-8"))
cfg["resident_count"] = 8          # 与 PCG 契约 RESIDENT_COUNT=8 对齐
cfg["resident_count_min"] = 5
cfg["resident_count_max"] = 12
cfg["_resident_count_note"] = "剧本可在 roster.count 里覆盖；这里是没走剧本时的默认值"
b.write_text(json.dumps(cfg, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print("balance.json resident_count =", cfg["resident_count"])

# ── 2. sim.new_game 接受外部名单 / 人数 ──
p = pathlib.Path(r"D:\shift-pixel\prototype\sim.gd")
s = p.read_text(encoding="utf-8")
orig = len(s)

old = '''func new_game(world_seed: int = 177162) -> void:
	rng.seed = world_seed
	# 角色由 resident_factory 生成（姓名来自 data/names/*.json 的四套文化包），
	# 不再读 data/residents.json 的硬编码名单。人数由剧本/难度决定。
	var FACTORY = load("res://resident_factory.gd")
	var count := int(config.get("resident_count", 6))
	var roster: Array = []
	if FACTORY != null:
		var factory = FACTORY.new()
		factory.setup(world_seed)
		roster = factory.make_roster(count, world_seed)
	else:
		# 极端兜底：工厂不可用时才退回固定名单，并在状态里标记 degraded
		var fallback = JSON.parse_string(FileAccess.get_file_as_string("res://data/residents.json"))
		roster = fallback if fallback is Array else []'''
new = '''## 开新局。
## roster_override：入局链（标题→剧本→捏人）已经产出名单时直接使用，
##   不再"先造 6 个默认人物再整体替换"——那会让 state 里一半字段属于被丢掉的人。
## resident_count：显式人数；<1 时按剧本/配置决定。
func new_game(world_seed: int = 177162, roster_override: Array = [], resident_count: int = -1) -> void:
	rng.seed = world_seed
	# 角色一律由 resident_factory 生成（姓名来自 data/names/*.json 的四套文化包）。
	# 人数优先级：显式参数 > 配置 resident_count > 契约默认 8。
	# 这里不再写死 6：主流程人数由剧本与工厂决定，6 只是 intake_reduced 这一档。
	var FACTORY = load("res://resident_factory.gd")
	var count := resident_count
	if count < 1:
		count = int(config.get("resident_count", 8))
	elif not config.is_empty() and not config.has("resident_count"):
		config["resident_count"] = count
	var roster: Array = []
	if roster_override is Array and not roster_override.is_empty():
		roster = roster_override.duplicate(true)
		count = roster.size()
	elif FACTORY != null:
		var factory = FACTORY.new()
		factory.setup(world_seed)
		roster = factory.make_roster(count, world_seed)
	else:
		# 极端兜底：工厂不可用时才退回固定名单，并在状态里标记 degraded
		var fallback = JSON.parse_string(FileAccess.get_file_as_string("res://data/residents.json"))
		roster = fallback if fallback is Array else []'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("sim.new_game patched, delta:", len(s) - orig)