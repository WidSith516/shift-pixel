extends SceneTree
## bench_ui_probe — 设施工单面板（点击场景设施标记打开的那一层）
##   ① 标题取设施中文名，副行给操作人与剩余工时
##   ② 同室 + 有料 → 列出可做工序，且点「制作」真的落账
##   ③ 不同室 → 一行可做的都没有，并写明「他不在旁边」
##   ④ 缺料/缺工具 → 收进「还差什么」，原因点名缺哪一样
##   ⑤ 工时是**本段**资源：review 之后回到 4 小时，不是终身额度
##   ⑥ material_label 不再让界面各写一份中文名

const SIM = preload("res://sim.gd")
const PANEL = preload("res://bench_panel.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("BU PASS | ", label)
	else:
		failures.append(label)
		printerr("BU FAIL | ", label)


func _first_alive(sm) -> String:
	for p in sm.state.residents:
		if not bool(p.get("dead", false)):
			return str(p.id)
	return ""


func _initialize() -> void:
	var sm = SIM.new()
	sm.new_game(20261119)
	sm._ensure_econ()
	var who := _first_alive(sm)
	check(who != "", "has_resident")

	# ⑥ 物资中文名
	check(sm.material_label("water") == "饮水", "label_water")
	check(sm.material_label("organic") == "有机类", "label_tag")
	check(sm.material_label("item:filter_cart") == "滤芯", "label_item")
	check(sm.material_label("food") == "食物", "label_food")

	# 设施分区来自数据，不写死在界面里
	check(sm.station_zone("galley") == 1, "station_zone_galley")
	check(sm.station_zone("medpost") == 4, "station_zone_medpost")
	check(sm.station_recipe_ids("galley").has("cook_meal"), "station_recipe_ids")

	# ② 同室 + 有料 → 可做
	sm.econ.add_item("ration_pack", 5)
	sm.state.stock["water"] = 20
	var rows: Array = sm.station_recipes(who, 1, "galley")
	check(rows.size() >= 1, "station_recipes_nonempty:%d" % rows.size())
	var ok_rows: Array = sm.craftable_at(who, 1, "galley")
	check(ok_rows.size() == 1, "craftable_one:%d" % ok_rows.size())
	if not ok_rows.is_empty():
		var r: Dictionary = ok_rows[0]
		check(str(r.get("output", "")) == "food", "row_has_output")
		check(int(r.get("output_qty", 0)) > 0, "row_has_qty")
		check(str(r.get("aux_tag", "")) == "organic", "row_has_aux")

	# ③ 不同室 → 可做数为 0，原因点名“同室”
	var away: Array = sm.craftable_at(who, 3, "galley")
	check(away.is_empty(), "away_not_craftable")
	var away_all: Array = sm.station_recipes(who, 3, "galley")
	check(not away_all.is_empty(), "away_still_lists_reason")
	if not away_all.is_empty():
		check(str((away_all[0] as Dictionary).get("reason", "")).find("同室") >= 0,
			"away_reason_mentions_room")

	# 面板本身
	var got: Array = []
	var p = PANEL.new()
	get_root().add_child(p)
	await process_frame
	p.setup(sm, who, 1, "galley", "李长治")
	p.refresh()
	await process_frame
	p.crafted.connect(func(rid: String, ok: bool, text: String):
		got.append({"rid": rid, "ok": ok, "text": text}))
	check(str(p._title.text).find("餐厨灶台") >= 0, "title_station_label")
	check(str(p._sub.text).find("李长治") >= 0, "sub_shows_operator")
	check(str(p._sub.text).find("4") >= 0, "sub_shows_hours")
	check(p._list.get_child_count() == 1, "panel_lists_one:%d" % p._list.get_child_count())
	check(not p._empty.visible, "empty_hidden_when_craftable")

	# 点「制作」按钮（走真实 UI 路径，不直接调 _craft）
	var before_food := int(sm.state.stock.get("food", 0))
	var line: Control = p._list.get_child(0)
	var btn: Button = null
	for c in line.get_children():
		if c is Button:
			btn = c
	check(btn != null, "craft_button_present")
	if btn != null:
		btn.pressed.emit()
		await process_frame
	check(got.size() == 1, "crafted_emitted:%d" % got.size())
	if not got.is_empty():
		check(bool((got[0] as Dictionary).get("ok", false)), "button_craft_ok:%s"
			% str((got[0] as Dictionary).get("text", "")))
		check(str((got[0] as Dictionary).get("text", "")).find("做好") >= 0 or str((got[0] as Dictionary).get("text", "")).find("Made:") >= 0,
			"toast_text_readable")
	check(int(sm.state.stock.get("food", 0)) > before_food, "output_applied_via_ui")
	check(sm.hours_left(who) < 4, "hours_deducted:%d" % sm.hours_left(who))

	# ⑤ 本段资源：review 之后回到满额
	sm.acknowledge_review()
	check(sm.hours_left(who) == 4, "hours_reset_after_review:%d" % sm.hours_left(who))

	# ④ 缺料 → 收进「还差什么」并点名
	sm.state.stock["water"] = 0
	sm.econ.items["ration_pack"] = 0
	p.refresh()
	await process_frame
	check(p._list.get_child_count() == 0, "no_craftable_when_short")
	check(p._empty.visible, "empty_visible_when_short")
	check(p._blocked.get_child_count() >= 1, "blocked_listed:%d" % p._blocked.get_child_count())
	var blocked_text := ""
	for c in p._blocked.get_children():
		blocked_text += str((c as Label).text)
	check(blocked_text.find("缺少") >= 0, "blocked_reason_names_missing")
	check(p._blocked_head.visible, "blocked_head_visible")

	# 关闭
	var closed := [false]
	p.closed.connect(func(): closed[0] = true)
	p._close()
	await process_frame
	check(bool(closed[0]), "close_emits")

	print("BU SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("BU FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
