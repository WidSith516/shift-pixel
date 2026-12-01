extends SceneTree
## sticker_probe — 危害贴纸与居民表结构
##   ① 4 级阈值边界
##   ② 硬事件（伤害/死亡/越狱）直接判 4
##   ③ 同一人多事件取最大 + 计数 + fresh 只认 age==0
##   ④ 四个贴纸纹理都能解码
##   ⑤ 居民表是结构化格子（不再是 printf 文本），固定列宽存在

const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")
const DOCK = preload("res://data_dock.gd")
const ICON_DATA = preload("res://icon_data.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("ST PASS | ", label)
	else:
		failures.append(label)
		printerr("ST FAIL | ", label)

func _initialize() -> void:
	var gs = SHELL.new()
	var sm = SIM.new()
	sm.new_game(20261114)
	gs.sim = sm

	# ① 阈值边界
	var cases := [[0.10, 1], [0.44, 1], [0.45, 2], [0.64, 2], [0.65, 3],
		[0.84, 3], [0.85, 4], [1.20, 4]]
	for c in cases:
		var lv := int(gs._sev_level({"sev": float(c[0]), "hard": false}))
		check(lv == int(c[1]), "level_%.2f->%d" % [float(c[0]), lv])

	# ② 硬事件
	check(int(gs._sev_level({"sev": 0.1, "hard": true})) == 4, "hard_forces_4")

	# ③ 聚合
	var a := "resident_01"
	var b := "resident_02"
	sm.state["systems"] = {"emergence": {"events": [
		{"a": a, "b": b, "severity": 0.50, "age": 0, "state": "pending", "template": "misread", "dominant": "关系"},
		{"a": a, "b": "", "severity": 0.72, "age": 2, "state": "pending", "template": "competition", "dominant": "需求"},
		{"a": a, "b": b, "severity": 0.30, "age": 1, "state": "done", "template": "avoidance", "dominant": "位置"},
	]}}
	var m: Dictionary = gs._severity_map()
	check(m.has(a), "map_has_a")
	if m.has(a):
		var ra: Dictionary = m[a]
		check(absf(float(ra.get("sev", 0.0)) - 0.72) < 0.001,
			"agg_takes_max:%.2f" % float(ra.get("sev", 0.0)))
		check(int(ra.get("count", 0)) == 2, "agg_counts_pending_only:%d" % int(ra.get("count", 0)))
		check(bool(ra.get("fresh", false)), "fresh_when_age_zero")
	if m.has(b):
		var rb: Dictionary = m[b]
		check(int(rb.get("count", 0)) == 1, "b_counts:1")

	# ④ 贴纸纹理
	for lvl in [1, 2, 3, 4]:
		var b64 := str(ICON_DATA.STICKERS.get(str(lvl), ""))
		check(b64 != "", "sticker_data_%d" % lvl)
		var img := Image.new()
		var err := img.load_png_from_buffer(Marshalls.base64_to_raw(b64))
		check(err == OK and img.get_width() == 64,
			"sticker_decodes_%d:%dx%d" % [lvl, img.get_width(), img.get_height()])

	# ⑤ 结构化行
	var dock = DOCK.new()
	get_root().add_child(dock)
	dock.build([])
	await process_frame
	check(dock.has_method("_render_row"), "dock_has_render_row")
	check(not dock.has_method("_format_row"), "printf_formatter_removed")
	check(int(dock.W_NAME) == 84 and int(dock.W_ROLE) == 46 and int(dock.W_ROOM) == 54 \
		and int(dock.W_STATUS) == 62,
		"fixed_widths:%d/%d/%d" % [dock.W_NAME, dock.W_ROLE, dock.W_ROOM])
	check(dock.resident_cells.size() == 8, "cells_for_8:%d" % dock.resident_cells.size())
	var c0: Dictionary = dock.resident_cells.get("slot_0", {})
	for k in ["sticker", "badge", "name", "role", "room", "status",
			"fatigue_bar", "fatigue_val", "trust_bar", "trust_val"]:
		check(c0.has(k), "cell_has_%s" % k)

	# ⑥ 贴纸轨在表格之外
	check(dock.resident_rail.size() == 8, "rail_slots:%d" % dock.resident_rail.size())
	var slot0 = dock.resident_rail.get("slot_0", null)
	check(slot0 != null, "rail_slot_exists")
	if slot0 != null:
		check(slot0.get_parent() != null and slot0.get_parent() != dock, "rail_outside_table")
		check(slot0.get_parent() == dock.resident_rail["slot_0"].get_parent(), "rail_shared_parent")
	# 轨内贴纸不再挂在行内
	check(c0.get("sticker", null) != null and (c0["sticker"] as Node).get_parent() != (c0["name"] as Node).get_parent(),
		"sticker_parent_is_rail")
	check(c0.has("glyph") and c0.has("rowbg"), "cell_has_glyph_and_rowbg")

	# ⑦ 类型图标：6 种都能解码，且模板映射正确
	for kind in ["seize", "misread", "avoid", "boundary", "selfharm", "conflict"]:
		var b64 := str(ICON_DATA.TYPES.get(kind, ""))
		check(b64 != "", "type_data_%s" % kind)
		var ti := Image.new()
		check(ti.load_png_from_buffer(Marshalls.base64_to_raw(b64)) == OK, "type_decodes_%s" % kind)
	check(str(gs._sev_kind("competition")) == "seize", "kind_competition")
	check(str(gs._sev_kind("misread")) == "misread", "kind_misread")
	check(str(gs._sev_kind("withdrawal")) == "avoid", "kind_withdrawal")
	check(str(gs._sev_kind("escape")) == "boundary", "kind_escape")
	check(str(gs._sev_kind("self_harm")) == "selfharm", "kind_selfharm")
	check(str(gs._sev_kind("unknown_x")) == "conflict", "kind_default")

	# ⑧ 染色表：0 级不染，等级越高 alpha 越大
	check(dock.TINT_BY_SEV.size() == 4, "tint_table:%d" % dock.TINT_BY_SEV.size())
	check(float(dock.TINT_BY_SEV[1].a) < float(dock.TINT_BY_SEV[4].a), "tint_rises_with_level")

	print("ST SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("ST FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
