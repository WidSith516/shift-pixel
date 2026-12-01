extends SceneTree
## process_audit — 完整进程验证：九段跑通，逐段记录生存压力与"待处理项"
##
## 要回答的问题：这一局到底有没有生存压力？红点（待确认收集品）会不会堆？
## 每段的信息量有多大？——全部用数字回答，不做判断。
##
## 每段一行：
##   PROC seg=1 phase=planning food=12 water=10 parts=3 order=62 poll=18 rel=71
##        pickups=0 events=2 deaths=0 sick=0 attn=2
## attn = pickups + 未处理事件，就是"界面必须提醒玩家的东西"的总量。

const SIM = preload("res://sim.gd")

var rows: Array = []


func _initialize() -> void:
	var sim = SIM.new()
	sim.new_game(20261108)
	for i in range(9):
		if str(sim.state.get("phase", "")) == "review":
			sim.acknowledge_review()
		var out: Dictionary = sim.execute(sim.default_board())
		var st = sim.state
		var pickups: Array = st.get("pending_pickups", [])
		var events: Array = []
		if sim.has_method("pending_events"):
			events = sim.pending_events()
		var sick := 0
		for p in st.get("residents", []):
			if bool((p as Dictionary).get("sick", false)):
				sick += 1
		var row := {
			"seg": i + 1, "phase": str(st.get("phase", "")),
			"food": int(st.stock.get("food", 0)), "water": int(st.stock.get("water", 0)),
			"parts": int(st.stock.get("parts", 0)),
			"order": int(st.get("order", 0)), "poll": int(st.get("pollution", 0)),
			"rel": int(st.get("reliability", 0)),
			"pickups": pickups.size(), "events": events.size(),
			"deaths": (st.get("deaths", []) as Array).size(), "sick": sick,
			"attn": pickups.size() + events.size(),
			"unserved": int(st.get("unserved", 0)),
			"outputs": out.get("outputs", {}),
		}
		rows.append(row)
		print("PROC seg=%d phase=%s food=%d water=%d parts=%d order=%d poll=%d rel=%d pickups=%d events=%d deaths=%d sick=%d attn=%d unserved=%d"
			% [row["seg"], row["phase"], row["food"], row["water"], row["parts"],
			row["order"], row["poll"], row["rel"], row["pickups"], row["events"],
			row["deaths"], row["sick"], row["attn"], row["unserved"]])
		if bool(st.get("finished", false)):
			print("PROC finished_at=%d" % (i + 1))
			break

	var max_attn := 0
	var sum_attn := 0
	var max_pick := 0
	var zero_water := 0
	var zero_food := 0
	for r in rows:
		max_attn = maxi(max_attn, int(r["attn"]))
		sum_attn += int(r["attn"])
		max_pick = maxi(max_pick, int(r["pickups"]))
		if int(r["water"]) <= 0:
			zero_water += 1
		if int(r["food"]) <= 0:
			zero_food += 1
	print("PROC SUMMARY segments=%d max_attn=%d avg_attn=%.1f max_pickups=%d zero_water_segments=%d zero_food_segments=%d deaths=%d"
		% [rows.size(), max_attn, float(sum_attn) / maxf(1.0, float(rows.size())),
		max_pick, zero_water, zero_food,
		(rows[rows.size() - 1]["deaths"] if not rows.is_empty() else 0)])
	quit(0)
