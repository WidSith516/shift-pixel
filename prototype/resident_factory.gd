extends RefCounted
## 角色生成器：全随机 + 玩家可重抽可微调。
##
## 设计依据（用户已确认）：
##  - 人数由剧本决定，不由玩家选
##  - 名字主要是姓名，支持异国文化族，姓名包按文化拆成 JSON 自动扫描
##  - 外观是全身分块拼合：头/躯干/四肢/衣物/配件各自独立，体形可变
##  - 去脸谱化、去年龄化
##  - 心理侧重精神障碍与防御机制，界面只给可观察行为，不展示诊断名

const NAMES = preload("res://name_pack.gd")
const SKILL = preload("res://skill_system.gd")
const DIRECTOR = preload("res://role_director.gd")
const PSYCHE_PATH := "res://data/psyche/conditions.json"
const AVATAR_PATH := "res://data/avatar/parts.json"
const BAKED_PATH := "res://data/avatar/baked_parts.json"

## 技能（沿用旧的任务体系，保证与 sim 兼容）
const SKILLS := ["ration", "water", "maintenance", "archive", "care", "liaison"]

var rng := RandomNumberGenerator.new()
var names
var psyche: Dictionary = {}
var avatar_parts: Dictionary = {}
## 烘库：程序化先生成、再固化的角色部件库（data/avatar/baked_parts.json）。
## 运行时优先从这里取"身份"（性别/体型/发型/服装/身高），
## 文件缺失时回退到完全程序化生成。
var baked_entries: Array = []
var _baked_bag: Array = []
var _baked_bag_index := 0

func setup(seed_value: int) -> void:
	rng.seed = seed_value ^ 0x7f4a7c15
	names = NAMES.new()
	names.setup(seed_value)
	psyche = _load_json(PSYCHE_PATH)
	avatar_parts = _load_json(AVATAR_PATH)
	baked_entries = _load_baked_entries()

func _load_baked_entries() -> Array:
	var doc: Dictionary = _load_json(BAKED_PATH)
	var entries: Array = doc.get("entries", [])
	return entries if entries is Array else []

func _load_json(path: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

## 生成一整个班次的角色
func make_roster(count: int, world_seed: int) -> Array:
	var out: Array = []
	var used_names: Dictionary = {}
	var director = DIRECTOR.new()
	for i in range(count):
		var person: Dictionary = make_resident(i, world_seed, used_names)
		person.goals = director.make_goals(world_seed + i * 3571, person.skills_detail)
		out.append(person)
	return out

## 生成单个角色。used_names 用于避免同班重名。
func make_resident(index: int, world_seed: int, used_names: Dictionary = {}) -> Dictionary:
	var gender: String = ["male", "female", "neutral"][rng.randi_range(0, 2)]
	var nm: Dictionary = names.make_person_name(gender)
	# 重名时再抽，最多 12 次
	var guard := 0
	while used_names.has(str(nm.display)) and guard < 12:
		nm = names.make_person_name(gender)
		guard += 1
	used_names[str(nm.display)] = true

	var person_id := "resident_%02d" % (index + 1)
	var condition: Dictionary = _pick_condition()
	var defense_id := ""
	# v2 格式：defenses 是权重字典 {defense_id: weight}
	var defense_map = condition.get("defenses", {})
	if defense_map is Dictionary and not (defense_map as Dictionary).is_empty():
		defense_id = _weighted_defense(defense_map)
	elif defense_map is Array and not (defense_map as Array).is_empty():
		# 兼容 v1 格式
		defense_id = str((defense_map as Array)[rng.randi_range(0, (defense_map as Array).size() - 1)])
	var defense: Dictionary = (psyche.get("defenses", {}) as Dictionary).get(defense_id, {})

	# ── 共病：约 55% 的角色带第二种障碍 ──
	# 之前 comorbidity.gd 只有探针在调，生成的人物永远只有一种障碍，
	# 「两种障碍互相加剧」这条设计从未在角色身上发生过。
	var comorbid: Dictionary = {}
	if rng.randf() < 0.55:
		var hub = preload("res://world_systems.gd")
		comorbid = hub.comorbid_profile(world_seed + index * 104729, str(condition.get("id", "")))
	if not bool(comorbid.get("ok", false)):
		comorbid = {}
	var observable_list: Array = (condition.get("observable", []) as Array).duplicate()
	if not comorbid.is_empty():
		# 主障碍表现全保留，次障碍只取一部分：否则一个人会显得「什么都有」
		var merged: Array = comorbid.get("observable", [])
		for line in merged:
			if observable_list.size() >= 5:
				break
			if not observable_list.has(line):
				observable_list.append(line)

	# 技能：一到两项，且不与条件需求直接冲突
	var skills: Array = []
	var skill_count := rng.randi_range(1, 2)
	var pool: Array = SKILLS.duplicate()
	for i in range(skill_count):
		if pool.is_empty():
			break
		var k: int = rng.randi_range(0, pool.size() - 1)
		skills.append(pool[k])
		pool.remove_at(k)

	var avatar: Dictionary = make_avatar(gender)
	avatar["id"] = person_id
	avatar["culture"] = str(nm.get("culture", "default"))
	avatar["face_style"] = "plain"

	return {
		"id": person_id,
		"name": str(nm.display),
		"name_data": nm,
		"gender": gender,
		"role": "居民",
		"skills": skills,
		"skills_detail": SKILL.init_skills(skills, world_seed + index * 7919),
		"primary_skill": str(skills[0]) if not skills.is_empty() else "",
		"goals": [],
		"last_task": "",
		"skill_note": _skill_note(skills),
		"avatar": avatar,
		"psyche": {
			"condition_id": str(condition.get("id", "")),
			"observable": observable_list,
			"needs": (condition.get("needs", []) as Array).duplicate(),
			"stressors": (condition.get("stressors", []) as Array).duplicate(),
			"defense_id": defense_id,
			"defense_observable": (defense.get("observable", []) as Array).duplicate(),
			"defense_cost": str(defense.get("cost", "")),
			"known_level": 0,
			"diagnosis_hidden": true,
			# 共病：combo 为空表示单一障碍；不为空时界面要显示「两种表现叠加」
			"comorbid": comorbid.get("combo", []),
			"comorbid_ok": not comorbid.is_empty(),
			"comorbid_dynamics": comorbid.get("dynamics", {}),
			"comorbid_describe": comorbid.get("describe", {}),
			"observable_all": observable_list,
		},
		# 经历片段：由条件 + 恐惧 + 边界组合生成，供 sim._records() 逐段揭露。
		# 不再依赖 data/residents.json 里手写的那三条 past；每个生成角色都有自己的一份。
		"past": _make_past(condition, defense_id),
		"boundary": _boundary_line(condition),
		# 旧流程需要的字段：工厂生成的角色必须补齐，否则 visible_profile 会因缺键返回空
		"coping": _coping_line(condition),
		"institution_note": "档案里写着一段旧记录，来源与授权状态未核。",
		"fear": _fear_from(condition),
		"preference": ["quiet", "company", "routine"][rng.randi_range(0, 2)],
		"fatigue": rng.randi_range(20, 50),
		"privacy": rng.randi_range(38, 72),
		"trust": rng.randi_range(38, 64),
		"anger": rng.randi_range(8, 24),
		"solidarity": rng.randi_range(35, 65),
		"self_interest": rng.randi_range(22, 68),
		"history_level": 0,
		"completed": 0,
		"memory": [],
		"known_response": "尚未沟通",
		"last_action": "未入班",
		"unmet": 0,
		"last_zone": 0,
		"wellness": 100,
		"sick": false,
		"dead": false,
		"death_record": {},
		"shortage_streak": 0,
	}

## 外观：全身分块拼合，体形可变
func make_avatar(sex_hint: String = "") -> Dictionary:
	var parts: Dictionary = avatar_parts
	# 完全切烘库：优先用烘焙条目里的身份（性别/体型/发型/服装/身高）
	var baked: Dictionary = {}
	if not baked_entries.is_empty():
		# 用"洗牌袋"抽取：纯随机在 12 人里容易只覆盖 4 种，
		# 洗牌保证一轮里每个烘库条目都用一次，人物差异更稳。
		if _baked_bag.is_empty():
			_baked_bag = baked_entries.duplicate()
			for i in range(_baked_bag.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var tmp = _baked_bag[i]
				_baked_bag[i] = _baked_bag[j]
				_baked_bag[j] = tmp
			_baked_bag_index = 0
		var pick = _baked_bag[_baked_bag_index % _baked_bag.size()]
		if sex_hint in ["male", "female", "neutral"] and pick is Dictionary and str((pick as Dictionary).get("sex", sex_hint)) != sex_hint:
			for candidate_index in range(_baked_bag.size()):
				var candidate = _baked_bag[candidate_index]
				if candidate is Dictionary and str((candidate as Dictionary).get("sex", "")) == sex_hint:
					pick = candidate
					_baked_bag[candidate_index] = _baked_bag[_baked_bag_index % _baked_bag.size()]
					break
		_baked_bag_index += 1
		if _baked_bag_index >= _baked_bag.size():
			_baked_bag.clear()
		if sex_hint in ["male", "female", "neutral"]:
			var sex_entries: Array = []
			for entry in baked_entries:
				if entry is Dictionary and str((entry as Dictionary).get("sex", "")) == sex_hint:
					sex_entries.append(entry)
			if not sex_entries.is_empty():
				pick = sex_entries[_baked_bag_index % sex_entries.size()]
		if pick is Dictionary:
			baked = pick
	# 头发：独立槽位，14 种发型 × 7 种发色
	var hair_list: Array = parts.get("hair", [])
	var hair: Dictionary = {}
	if not baked.is_empty():
		hair = _part_by_id(hair_list, str(baked.get("hair", "")))
	if hair.is_empty():
		hair = hair_list[rng.randi_range(0, hair_list.size() - 1)] if not hair_list.is_empty() else {}
	var color_list: Array = parts.get("hair_colors", [])
	var hair_color: Dictionary = {}
	if not color_list.is_empty():
		var total_w := 0.0
		for c in color_list:
			total_w += float(c.get("weight", 1.0))
		var roll := rng.randf() * total_w
		var cur := 0.0
		for c in color_list:
			cur += float(c.get("weight", 1.0))
			if roll <= cur:
				hair_color = c
				break
		if hair_color.is_empty():
			hair_color = color_list[color_list.size() - 1]
	# 身体四维度：肩宽/髂宽/胸廓/肢体粗细，各三档自由组合
	var dims: Dictionary = parts.get("body_dims", {})
	var body_dims := {}
	for key in ["shoulder_width", "hip_width", "chest_depth", "limb_girth"]:
		var opts: Array = dims.get(key, [])
		if opts.is_empty():
			continue
		var pick: Dictionary = opts[rng.randi_range(0, opts.size() - 1)]
		body_dims[key] = {"id": str(pick.id), "label": str(pick.label), "mult": float(pick.mult)}
	var head: Dictionary = _pick_dict(parts.get("head", []))
	var torso: Dictionary = _pick_dict(parts.get("torso", []))
	var arms: Dictionary = _pick_dict(parts.get("arms", []))
	var legs: Dictionary = _pick_dict(parts.get("legs", []))
	var posture: Dictionary = _pick_dict(parts.get("posture", []))
	var cloth: Dictionary = {}
	if not baked.is_empty():
		cloth = _part_by_id(parts.get("clothing", []), str(baked.get("clothing", "")))
	if cloth.is_empty():
		cloth = _pick_dict(parts.get("clothing", []))
	var acc: Dictionary = _pick_dict(parts.get("accessory", []))
	var cover: Dictionary = _pick_dict(parts.get("face_cover", []))
	# 体形缩放：由躯干与腿的比例决定，不是单一 scale
	var sex: String = str(baked.get("sex", "")) if not baked.is_empty() else sex_hint if sex_hint in ["male", "female", "neutral"] else ["male", "female", "neutral"][rng.randi_range(0, 2)]
	if not (sex in ["male", "female", "neutral"]):
		sex = "neutral"
	# 体态肥瘦：0.84（清瘦）~1.24（壮实），与性别独立组合
	var build := float(baked.get("build", 0.0)) if not baked.is_empty() else snappedf(rng.randf_range(0.84, 1.24), 0.01)
	if build <= 0.0:
		build = snappedf(rng.randf_range(0.84, 1.24), 0.01)
	var shoulder_mult := float(body_dims.get("shoulder_width", {}).get("mult", 1.0))
	var hip_mult := float(body_dims.get("hip_width", {}).get("mult", 1.0))
	var chest_mult := float(body_dims.get("chest_depth", {}).get("mult", 1.0))
	var limb_mult := float(body_dims.get("limb_girth", {}).get("mult", 1.0))
	# 男女差异：肩胯比 + 胸廓，落在比例上（不是换脸）
	if sex == "female":
		shoulder_mult *= 0.96
		hip_mult *= 1.05
		chest_mult *= 1.02
	elif sex == "male":
		shoulder_mult *= 1.04
		hip_mult *= 0.96
		limb_mult *= 1.03
	var torso_h: float = float((torso.get("size", [0.46, 0.58, 0.26]) as Array)[1])
	var leg_upper: float = float((legs.get("upper", [0.14, 0.32, 0.14]) as Array)[1])
	var leg_lower: float = float((legs.get("lower", [0.12, 0.30, 0.12]) as Array)[1])
	var arm_upper: float = float((arms.get("upper", [0.11, 0.26, 0.11]) as Array)[1])
	var arm_lower: float = float((arms.get("lower", [0.10, 0.24, 0.10]) as Array)[1])
	var total_h: float = torso_h + leg_upper + leg_lower + 0.44
	return {
		"head": head,
		"hair": hair,
		"hair_color": hair_color,
		"body_dims": body_dims,
		"face_cover": cover,
		"torso": torso,
		"arms": arms,
		"legs": legs,
		"posture": posture,
		"clothing": cloth,
		"accessory": acc,
		"sex": sex,
		"build": build,
		"skin_tone": str((head.get("shade", "a"))),
		"proportions": {
			"height_m": float(baked.get("height_m", 0.0)) if not baked.is_empty() and float(baked.get("height_m", 0.0)) > 0.0 else snappedf(total_h * (0.94 + (build - 1.0) * 0.10), 0.01),
			"torso_h": torso_h,
			"leg_h": snappedf(leg_upper + leg_lower, 0.01),
			"arm_h": snappedf(arm_upper + arm_lower, 0.01),
			"leg_ratio": snappedf((leg_upper + leg_lower) / maxf(total_h, 0.01), 0.01),
			"shoulder_mult": shoulder_mult,
			"hip_mult": hip_mult,
			"chest_mult": chest_mult,
			"limb_mult": limb_mult,
			"build": build,
		},
		"surface": _surface_note(),
	}

func _pick_dict(arr: Array) -> Dictionary:
	if arr.is_empty():
		return {}
	var entry = arr[rng.randi_range(0, arr.size() - 1)]
	return entry if entry is Dictionary else {}

## 按 id 在零件表里找条目（烘库只存 id，完整参数仍在 parts.json）
func _part_by_id(arr: Array, id: String) -> Dictionary:
	if id == "":
		return {}
	for it in arr:
		if it is Dictionary and str((it as Dictionary).get("id", "")) == id:
			return (it as Dictionary).duplicate(true)
	return {}

func _pick_condition() -> Dictionary:
	var list: Array = psyche.get("conditions", [])
	if list.is_empty():
		return {}
	var entry = list[rng.randi_range(0, list.size() - 1)]
	return entry if entry is Dictionary else {}

func _surface_note() -> String:
	var wear: Array = ["袖口磨白", "肘部补过", "下摆起球", "鞋跟偏磨", "领口松了", "口袋线头", "膝上有旧渍"]
	var clean: Array = ["干净", "刚洗过", "有洗涤剂味"]
	if rng.randf() < 0.75:
		return str(wear[rng.randi_range(0, wear.size() - 1)])
	return str(clean[rng.randi_range(0, clean.size() - 1)])

func _skill_note(skills: Array) -> String:
	var notes := {
		"ration": "会算份量，也会算谁排在后面。",
		"water": "熟悉净水流程，知道滤材什么时候该换。",
		"maintenance": "能修东西，但不喜欢被人催。",
		"archive": "记性好，愿意把话写下来。",
		"care": "照顾人不算工时，但他一直在做。",
		"liaison": "能和外面的人说上话。",
	}
	var out: Array = []
	for s in skills:
		out.append(str(notes.get(str(s), "")))
	return " ".join(out)

func _boundary_line(condition: Dictionary) -> String:
	var needs: Array = condition.get("needs", [])
	if needs.is_empty():
		return "有自己的界限，具体说不清。"
	return "需要：%s。" % str(needs[0])

## 生成三条「可被逐段揭露」的经历片段。
## 关键：只用可观察措辞，不含诊断名、不含结论；与 conditions 的 needs/stressors 对齐。
func _make_past(condition: Dictionary, defense_id: String) -> Array:
	var needs: Array = condition.get("needs", [])
	var stressors: Array = condition.get("stressors", [])
	var obs: Array = condition.get("observable", [])
	var out: Array = []
	var n0 := str(needs[0]) if needs.size() > 0 else "稳定的作息"
	var s0 := str(stressors[0]) if stressors.size() > 0 else "临时改动"
	var o0 := str(obs[0]) if obs.size() > 0 else "习惯先观察再开口"
	out.append("旧记录里提到：%s 的时候，%s。来源是转班摘要，未经本人复核。" % [s0, o0])
	out.append("上一处机构留下的评语写着「配合度一般」，但同一页也记着：他反复确认过 %s。" % n0)
	out.append("本人只说过一句：「%s 这件事，别替我写结论。」其余没有记录。" % s0)
	return out

func _fear_from(condition: Dictionary) -> String:
	var stressors: Array = condition.get("stressors", [])
	if stressors.is_empty():
		return "unknown"
	var s := str(stressors[0])
	if s.contains("敲门") or s.contains("靠近"):
		return "privacy"
	if s.contains("追问") or s.contains("复述"):
		return "exposure"
	if s.contains("点名") or s.contains("发言"):
		return "exposure"
	return "uncertainty"

## 只返回可观察行为，绝不返回诊断名
func observable_only(resident: Dictionary) -> Dictionary:
	var p: Dictionary = resident.get("psyche", {})
	return {
		"observable": p.get("observable", []),
		"defense_observable": p.get("defense_observable", []),
		"defense_cost": str(p.get("defense_cost", "")),
		"needs": p.get("needs", []),
		"stressors": p.get("stressors", []),
		"known_level": int(p.get("known_level", 0)),
	}

## 玩家微调：改名字/性别/外观件；不能消除短板
func tweak(resident: Dictionary, field: String, value) -> Dictionary:
	var updated: Dictionary = resident.duplicate(true)
	match field:
		"name":
			updated.name = str(value)
		"call_sign":
			if updated.has("name_data"):
				updated.name_data.call_sign = str(value)
		"gender":
			if str(value) in ["male", "female", "neutral"]:
				updated.gender = str(value)
		"reroll_avatar":
			updated.avatar = make_avatar(str(updated.get("gender", "")))
		"avatar_part":
			if value is Dictionary:
				var slot := str(value.get("slot", ""))
				var part: Dictionary = value.get("part", {})
				if updated.has("avatar") and not part.is_empty():
					updated.avatar[slot] = part
		"reroll_psyche":
			var c: Dictionary = _pick_condition()
			updated.psyche.condition_id = str(c.get("id", ""))
			updated.psyche.observable = (c.get("observable", []) as Array).duplicate()
			updated.psyche.needs = (c.get("needs", []) as Array).duplicate()
			updated.psyche.stressors = (c.get("stressors", []) as Array).duplicate()
			# v2 的 defenses 是权重字典 {id: weight}，v1 是数组——两种都要能取，
			# 之前这里强转 Array 后按数组下标访问，点"换行为侧写"直接崩。
			var dm = c.get("defenses", {})
			var did := ""
			if dm is Dictionary and not (dm as Dictionary).is_empty():
				did = _weighted_defense(dm)
			elif dm is Array and not (dm as Array).is_empty():
				did = str((dm as Array)[rng.randi_range(0, (dm as Array).size() - 1)])
			if did != "":
				updated.psyche.defense_id = did
				var df: Dictionary = (psyche.get("defenses", {}) as Dictionary).get(did, {})
				updated.psyche.defense_observable = (df.get("observable", []) as Array).duplicate()
				updated.psyche.defense_cost = str(df.get("cost", ""))
			else:
				updated.psyche.defense_id = ""
				updated.psyche.defense_observable = []
				updated.psyche.defense_cost = ""
	return updated

func _coping_line(condition: Dictionary) -> String:
	var defenses = condition.get("defenses", {})
	if defenses is Dictionary:
		if (defenses as Dictionary).is_empty():
			return "说不清，先看着。"
		var d := str((defenses as Dictionary).keys()[0])
		return _coping_label(d)
	if defenses is Array:
		if (defenses as Array).is_empty():
			return "说不清，先看着。"
		return _coping_label(str((defenses as Array)[0]))
	return "说不清，先看着。"

func _coping_label(d: String) -> String:
	var lines := {
		"intellectualizing": "把事说成道理",
		"projection": "觉得别人在针对自己",
		"reaction_formation": "对最在意的人格外客气",
		"humor": "越难越讲冷笑话",
		"sublimation": "把手上的活做到极细",
		"denial": "说自己没事",
		"splitting": "把人分成可靠的与没救的",
		"numbing": "讲惨事时语气很平",
		"avoidance": "绕着走",
		"distancing": "用第三人称说自己",
		"checking": "反复确认",
		"somatizing": "身上先难受",
		"scanning": "进门先看出口",
		"acting_out": "不说直接做",
		"turning_against_self": "把错都揽到自己身上",
		"dissociative_denial": "问到就空了",
		"primitive_idealization": "只听某一个人的",
		"devaluation_of_self": "还没做就说不行",
		"projective_identification": "把人逼成他怕的样子",
		"projective_identification_weak": "把没事问成有事",
		"social_smiling": "一直笑",
		"triangulation": "找第三个人说",
		"suppression": "先压着",
		"idealization": "把人想得太好",
		"devaluation": "把人想得太坏",
		"omnipotence": "什么都自己扛",
		"passive_aggression": "答应但拖着",
		"identification_aggressor": "用受过的规矩压人",
	}
	return str(lines.get(d, "自己扛着"))

## 按权重从防御字典里选一个
func _weighted_defense(map: Dictionary) -> String:
	var total := 0.0
	for k in map:
		total += float(map[k])
	if total <= 0.0:
		return ""
	var roll := rng.randf() * total
	var cur := 0.0
	for k in map:
		cur += float(map[k])
		if roll <= cur:
			return str(k)
	return str(map.keys()[map.keys().size() - 1])
