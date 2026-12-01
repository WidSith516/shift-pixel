extends RefCounted
## 经济循环：收集品持有 + 耐用件磨损 + 双输入单输出配方执行。
##
## 设计前提（用户确认）：**没有工业能力**。
##   · 零件、滤芯、工具、布料、化学品都只能捡，不能造
##   · 设施内能做的只有"加工"：烹煮、过滤、修补、包扎、整理
##   · 因此配方的产出被白名单限制（food/water/aid/reliability/assessment…），
##     由 tools/build_economy.py 在构建期校验，运行期再兜一层
##
## 耐用件模型：件数 + 各自电量。装上的一件按次磨损，归零即损坏，必须换新。

const DATA_PATH := "res://data/economy/economy.json"

var collectibles: Dictionary = {}      # id -> 定义
var recipes: Dictionary = {}           # id -> 定义
var items: Dictionary = {}             # id -> 持有数（受 stack 限制）
var durables: Dictionary = {}          # id -> 当前电量（0 表示没有在装的）
var producible: Dictionary = {}        # 允许产出的键
var load_error := ""
## 外部库存（sim.state.stock）：主料可以是 water/food/parts 这类库存键
var stock: Dictionary = {}


func setup() -> bool:
	if not FileAccess.file_exists(DATA_PATH):
		load_error = "economy.json 缺失"
		return false
	var doc = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not (doc is Dictionary):
		load_error = "economy.json 解析失败"
		return false
	for c in (doc.get("collectibles", []) as Array):
		var d: Dictionary = c
		collectibles[str(d.get("id", ""))] = d
	for r in (doc.get("recipes", []) as Array):
		var d2: Dictionary = r
		recipes[str(d2.get("id", ""))] = d2
	for k in (doc.get("no_industry", []) as Array):
		producible[str(k)] = true
	items.clear()
	durables.clear()
	load_error = ""
	return true


## 绑定外部库存；主料查不到收集品时从这里取
func bind_stock(d: Dictionary) -> void:
	stock = d


## 某个 id 当前可用量：收集品看背包，否则看库存
func have(id: String) -> int:
	if collectibles.has(id):
		return count(id)
	return int(stock.get(id, 0))


## 扣减：来源与 have() 一致
func _spend(id: String, n: int) -> void:
	if collectibles.has(id):
		items[id] = maxi(0, count(id) - n)
	else:
		stock[id] = maxi(0, int(stock.get(id, 0)) - n)


## ---------- 持有 ----------

func stack_cap(id: String) -> int:
	var d: Dictionary = collectibles.get(id, {})
	return maxi(1, int(d.get("stack", 1)))


func add_item(id: String, n: int = 1) -> int:
	"""加入背包，返回实际加入的数量（受堆叠上限限制）。"""
	if not collectibles.has(id):
		return 0
	var cap := stack_cap(id)
	var cur := int(items.get(id, 0))
	var room := maxi(0, cap - cur)
	var take := mini(room, maxi(0, n))
	if take > 0:
		items[id] = cur + take
	return take


func count(id: String) -> int:
	return int(items.get(id, 0))


func tag_supply(tag: String) -> int:
	"""某个泛型 tag 目前能提供多少件。"""
	var total := 0
	for id in items:
		var d: Dictionary = collectibles.get(id, {})
		if str(d.get("tag", "none")) == tag:
			total += int(items[id])
	return total


## ---------- 耐用件 ----------

func equip_durable(id: String) -> bool:
	"""把一件装上去：消耗背包 1 件，电量取定义里的 charge。"""
	if not collectibles.has(id):
		return false
	var d: Dictionary = collectibles[id]
	var maxc := int(d.get("charge", 0))
	if maxc <= 0 or count(id) <= 0:
		return false
	items[id] = count(id) - 1
	durables[id] = maxc
	return true


func durable_charge(id: String) -> int:
	return int(durables.get(id, 0))


func wear_durable(id: String, amount: int = 1) -> int:
	"""磨损；返回剩余电量。归零即损坏，从"在装"里移除。"""
	if not durables.has(id):
		return 0
	var left := maxi(0, int(durables[id]) - maxi(0, amount))
	if left <= 0:
		durables.erase(id)
		return 0
	durables[id] = left
	return left


## ---------- 生成 ----------
## 与 tools/build_economy.py 的分布模型保持一致：权重 = 稀有度权重 x 房间亲和。
## 房间亲和就是 collectible.rooms 列表里是否包含该 archetype。

func rarity_weight(rarity: String) -> float:
	match rarity:
		"common":
			return 6.0
		"uncommon":
			return 3.0
		"anomaly":
			return 1.0
		_:
			return 0.0


func candidates_for(archetype: String) -> Array:
	var out: Array = []
	for id in collectibles:
		var d: Dictionary = collectibles[id]
		var rooms: Array = d.get("rooms", [])
		if rooms.has(archetype):
			var w := rarity_weight(str(d.get("rarity", "")))
			if w > 0.0:
				out.append({"id": str(id), "w": w})
	return out


## 在某类房间里抽一件收集品；房间没有候选时返回空字符串。
## rng 由调用方传入（RandomNumberGenerator），保证可按种子复现。
func spawn_for_room(archetype: String, rng: RandomNumberGenerator) -> String:
	var cand := candidates_for(archetype)
	if cand.is_empty():
		return ""
	var total := 0.0
	for c in cand:
		total += float((c as Dictionary)["w"])
	if total <= 0.0:
		return ""
	var pick := rng.randf() * total
	var acc := 0.0
	for c in cand:
		var cd: Dictionary = c
		acc += float(cd["w"])
		if pick <= acc:
			return str(cd["id"])
	return str((cand[cand.size() - 1] as Dictionary)["id"])


## 某个 archetype 的期望占比（与校验脚本同一算法），供探针交叉核对
func expected_share(archetype: String) -> Dictionary:
	var cand := candidates_for(archetype)
	var total := 0.0
	for c in cand:
		total += float((c as Dictionary)["w"])
	var out := {}
	if total <= 0.0:
		return out
	for c in cand:
		var cd: Dictionary = c
		out[str(cd["id"])] = float(cd["w"]) / total
	return out


## ---------- 配方 ----------

func _aux_available(rec: Dictionary) -> bool:
	var aux := str(rec.get("aux_tag", ""))
	var need := int(rec.get("aux_qty", 0))
	if need <= 0:
		return true
	if aux.begins_with("item:"):
		var want := aux.split(":", true, 1)[1]
		# 在装的耐用件也算
		return count(want) >= need or durable_charge(want) > 0
	return tag_supply(aux) >= need


func can_run(recipe_id: String) -> Dictionary:
	var rec: Dictionary = recipes.get(recipe_id, {})
	if rec.is_empty():
		return {"ok": false, "reason": "未知配方"}
	var out := str(rec.get("output", ""))
	if not producible.has(out):
		return {"ok": false, "reason": "无工业能力，无法产出 %s" % out}
	var prim := str(rec.get("primary", ""))
	var pqty := int(rec.get("primary_qty", 0))
	if pqty > 0 and have(prim) < pqty:
		return {"ok": false, "reason": "缺少主料 %s" % prim}
	if not _aux_available(rec):
		return {"ok": false, "reason": "缺少辅料 %s" % str(rec.get("aux_tag", ""))}
	var tool := str(rec.get("needs_tool", ""))
	if tool != "" and count(tool) <= 0:
		return {"ok": false, "reason": "缺少工具 %s" % tool}
	return {"ok": true, "reason": ""}


func run(recipe_id: String) -> Dictionary:
	"""执行一次配方。返回 {ok, reason, consumed, output, qty}。不改库存账本，只动本模块。"""
	var chk := can_run(recipe_id)
	if not bool(chk["ok"]):
		return {"ok": false, "reason": str(chk["reason"]), "consumed": {}, "output": "", "qty": 0}
	var rec: Dictionary = recipes[recipe_id]
	var consumed := {}

	var prim := str(rec.get("primary", ""))
	var pqty := int(rec.get("primary_qty", 0))
	if pqty > 0:
		_spend(prim, pqty)
		consumed[prim] = pqty

	var aux := str(rec.get("aux_tag", ""))
	var aqty := int(rec.get("aux_qty", 0))
	if aqty > 0:
		if aux.begins_with("item:"):
			var want := aux.split(":", true, 1)[1]
			# 优先吃背包，其次磨在装的那件
			var from_pack := mini(aqty, count(want))
			if from_pack > 0:
				items[want] = count(want) - from_pack
				consumed[want] = from_pack
			var rest := aqty - from_pack
			if rest > 0 and durable_charge(want) > 0:
				wear_durable(want, rest)
				consumed[want] = int(consumed.get(want, 0)) + rest
		else:
			var left := aqty
			for id in items.keys():
				if left <= 0:
					break
				var d: Dictionary = collectibles.get(id, {})
				if str(d.get("tag", "none")) != aux:
					continue
				var take := mini(left, count(id))
				items[id] = count(id) - take
				consumed[id] = int(consumed.get(id, 0)) + take
				left -= take

	return {
		"ok": true, "reason": "",
		"consumed": consumed,
		"output": str(rec.get("output", "")),
		"qty": int(rec.get("output_qty", 0)),
		"pollution": int(rec.get("pollution", 0)),
		"reliability": int(rec.get("reliability", 0)),
	}
