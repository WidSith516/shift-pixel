extends SceneTree
## bake_avatar_parts — 把程序化生成的角色部件烘焙成 JSON 资产库。
## 用法：godot --headless --path prototype --script res://tools/bake_avatar_parts.gd
## 产物：prototype/data/avatar/baked_parts.json
## 设计：程序化先跑通形态，再把"可用的成品"固化成可审阅、可手改的资产库。
const FACT = preload("res://resident_factory.gd")
const SHAPE = preload("res://body_shape.gd")
const OUT_PATH := "res://data/avatar/baked_parts.json"
const COUNT := 24

func _initialize() -> void:
	var f = FACT.new()
	f.setup(20261112)
	# 不再依赖随机 roster：随机采样会让烘焙库集中在少数组合上
	# （实测 24 条里 6 条同发型），角色库看起来就"只有几个人"。
	# 改为系统性覆盖：发型逐个轮转、服装错位步进、性别与文化轮流、体型离散取点。
	var pj = JSON.parse_string(FileAccess.get_file_as_string("res://data/avatar/parts.json"))
	var hair_list: Array = (pj.get("hair", []) as Array) if pj is Dictionary else []
	var cloth_list: Array = (pj.get("clothing", []) as Array) if pj is Dictionary else []
	if hair_list.is_empty() or cloth_list.is_empty():
		printerr("BAKE_PAYLOAD ERROR parts.json empty")
		quit(1)
		return
	var sexes := ["male", "female", "neutral"]
	var cultures := ["zh_mainland", "zh_south", "slavic", "latin_west"]
	var builds := [0.88, 1.00, 1.12, 0.95, 1.06]
	var heals := [1.66, 1.72, 1.78, 1.60, 1.75]
	var entries: Array = []
	for i in range(COUNT):
		var hair_item: Dictionary = hair_list[i % hair_list.size()]
		var cloth_item: Dictionary = cloth_list[(i * 5) % cloth_list.size()]
		var sex := str(sexes[i % sexes.size()])
		# 女性不得用明显男性的短发剪影？不限制——疗养院里谁都能剪任何发型。
		var av := {
			"id": "baked_%02d" % (i + 1),
			"sex": sex,
			"culture": str(cultures[i % cultures.size()]),
			"build": float(builds[i % builds.size()]),
			"hair": hair_item,
			"hair_color": {"id": "c", "color": "241f1c"},
			"clothing": cloth_item,
			"proportions": {"height_m": float(heals[i % heals.size()]),
				"torso_h": 0.58, "leg_h": 0.62, "arm_h": 0.57, "leg_ratio": 0.38,
				"shoulder_mult": 1.0, "hip_mult": 1.0, "limb_mult": 1.0,
				"chest_mult": 1.0, "build": float(builds[i % builds.size()])},
		}
		var body := {"build": float(av["build"]), "sex": sex}
		var pal := {"skin": Color("c8a288"), "cloth": Color("5f6f68"), "trouser": Color("43504c"),
			"shoe": Color("2a2c2d"), "hair": Color("241f1c"), "gauze": Color("dcd8c6")}
		var parts: Array = SHAPE.build_person(av, body, pal)
		var packed: Array = []
		for prt in parts:
			var d: Dictionary = prt
			var c: Vector3 = d.get("center", Vector3.ZERO)
			var s: Vector3 = d.get("size", Vector3.ONE * 0.05)
			var col: Color = d.get("color", Color.WHITE)
			packed.append({
				"bone": str(d.get("bone", "")),
				"c": [snappedf(c.x, 0.001), snappedf(c.y, 0.001), snappedf(c.z, 0.001)],
				"s": [snappedf(s.x, 0.001), snappedf(s.y, 0.001), snappedf(s.z, 0.001)],
				"col": col.to_html(false),
				"slot": str(d.get("slot", "")),
			})
		entries.append({
			"id": "baked_%02d" % (i + 1),
			"sex": body.sex,
			"build": body.build,
			"hair": str((av.get("hair", {}) as Dictionary).get("id", "")),
			"clothing": str((av.get("clothing", {}) as Dictionary).get("id", "")),
			"height_m": float((av.get("proportions", {}) as Dictionary).get("height_m", 1.72)),
			"parts": packed,
		})
	var doc := {
		"schema": 1,
		"note": "baked from body_shape.build_person; procedural first, library second",
		"source_seed": 20261112,
		"count": entries.size(),
		"entries": entries,
	}
	var json := JSON.stringify(doc, "  ")
	# 沙箱里 Godot 进程无法直接写文件（FileAccess ERR 12），所以把成品打到 stdout，
	# 由 tools/bake_avatar.py 落盘。
	print("BAKE_PAYLOAD %s" % Marshalls.utf8_to_base64(json))
	print("BAKE ok | entries=%d bytes=%d" % [entries.size(), json.length()])
	quit(0)
