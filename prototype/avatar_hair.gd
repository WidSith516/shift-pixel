extends RefCounted
## 头发分件系统：**五槽位 × 型编号**，预设 + 局部换装。
##
## 槽位：cap(顶盖) / fringe(刘海) / side(鬓角) / back(后发) / tail(尾巴)
## 每个槽位有独立的型表，可单独替换；预设只是把五个槽位各选一个型。
## 所有分件都挂在 head 骨上，不用骨骼物理（仅造型），许可斜放（rot）。
##
## 长度档沿用 TIERS：super_short / short / medium / shoulder / chest / waist /
## hip / floor（发梢可低到脚面）。

const TIERS := {
	"super_short": {"bottom": 0.150, "layers": 1, "cols": 4, "cap_y": 0.212,
		"cap_h": 0.070, "side_top": 0.232, "side_bottom": 0.104, "side_w": 0.033,
		"back_w": 0.171, "spread": 0.000, "drift": 0.000},
	"short": {"bottom": 0.052, "layers": 3, "cols": 9, "cap_y": 0.214,
		"cap_h": 0.084, "side_top": 0.240, "side_bottom": 0.062, "side_w": 0.036,
		"back_w": 0.180, "spread": 0.004, "drift": -0.004},
	"medium": {"bottom": -0.060, "layers": 3, "cols": 10, "cap_y": 0.216,
		"cap_h": 0.088, "side_top": 0.244, "side_bottom": 0.010, "side_w": 0.039,
		"back_w": 0.189, "spread": 0.008, "drift": -0.008},
	"shoulder": {"bottom": -0.190, "layers": 3, "cols": 9, "cap_y": 0.217,
		"cap_h": 0.090, "side_top": 0.246, "side_bottom": -0.090, "side_w": 0.043,
		"back_w": 0.198, "spread": 0.014, "drift": -0.014},
	"chest": {"bottom": -0.300, "layers": 3, "cols": 10, "cap_y": 0.218,
		"cap_h": 0.092, "side_top": 0.246, "side_bottom": -0.170, "side_w": 0.044,
		"back_w": 0.203, "spread": 0.020, "drift": -0.020},
	"waist": {"bottom": -0.410, "layers": 3, "cols": 10, "cap_y": 0.218,
		"cap_h": 0.092, "side_top": 0.246, "side_bottom": -0.240, "side_w": 0.046,
		"back_w": 0.207, "spread": 0.026, "drift": -0.026},
	"hip": {"bottom": -0.530, "layers": 3, "cols": 9, "cap_y": 0.219,
		"cap_h": 0.094, "side_top": 0.246, "side_bottom": -0.300, "side_w": 0.048,
		"back_w": 0.211, "spread": 0.032, "drift": -0.034},
	"floor": {"bottom": -1.360, "layers": 2, "cols": 9, "cap_y": 0.219,
		"cap_h": 0.094, "side_top": 0.246, "side_bottom": -0.420, "side_w": 0.049,
		"back_w": 0.216, "spread": 0.040, "drift": -0.048},
}

## ── 槽位一：cap 顶盖 ──
const CAP_TYPES := {
	"cap_round": {"label": "圆顶", "corner": 0.24, "crown": 0.56},
	"cap_flat": {"label": "平顶", "corner": 0.10, "crown": 0.44},
	"cap_swept": {"label": "后掠", "corner": 0.30, "crown": 0.50, "sweep": 0.014},
}

## ── 槽位二：fringe 刘海（8 型 + 呆毛），全部在眉上，允许斜放 ──
const FRINGE_TYPES := {
	"f_thick": {"label": "齐眉厚", "y": 0.208, "h": 0.034, "w": 0.170, "dz": 0.096,
		"d": 0.034, "parting": "none"},
	"f_overbrow": {"label": "过眉厚", "y": 0.198, "h": 0.050, "w": 0.172, "dz": 0.098,
		"d": 0.036, "parting": "none"},
	"f_side": {"label": "侧分斜", "y": 0.200, "h": 0.034, "w": 0.104, "dz": 0.096,
		"d": 0.034, "parting": "side", "tilt": 0.010},
	"f_center": {"label": "中分露额", "y": 0.200, "h": 0.032, "w": 0.072, "dz": 0.096,
		"d": 0.034, "parting": "center", "gap": 0.014},
	"f_wispy": {"label": "碎刘海", "y": 0.202, "h": 0.026, "w": 0.034, "dz": 0.096,
		"d": 0.030, "parting": "none", "count": 5, "gap": 0.009},
	"f_short_round": {"label": "短圆", "y": 0.208, "h": 0.022, "w": 0.132, "dz": 0.092,
		"d": 0.030, "parting": "none"},
	"f_long_two": {"label": "长两缕", "y": 0.200, "h": 0.034, "w": 0.058, "dz": 0.096,
		"d": 0.034, "parting": "center", "gap": 0.020, "drop": -0.130},
	"f_none": {"label": "后梳无刘海", "parting": "none"},
	"f_ahoge": {"label": "呆毛/进气口", "y": 0.204, "h": 0.028, "w": 0.124, "dz": 0.094,
		"d": 0.032, "parting": "none", "ahoge": true},
}

## ── 槽位三：side 鬓角 ──
const SIDE_TYPES := {
	"s_short": {"label": "短鬓", "tier": "short"},
	"s_medium": {"label": "中鬓", "tier": "medium"},
	"s_long": {"label": "长鬓", "tier": "chest"},
	"s_undercut": {"label": "铲青", "none": true},
}

## ── 槽位四：back 后发 ──
const BACK_TYPES := {
	"b_short": {"label": "短后发", "tier": "short"},
	"b_medium": {"label": "中后发", "tier": "medium"},
	"b_chest": {"label": "胸长", "tier": "chest"},
	"b_waist": {"label": "腰长", "tier": "waist"},
	"b_floor": {"label": "及地", "tier": "floor"},
}

## ── 槽位五：tail 尾巴/附加造型 ──
const TAIL_TYPES := {
	"t_none": {"label": "无"},
	"t_ponytail": {"label": "马尾"},
	"t_low_tail": {"label": "低马尾"},
	"t_side_braid": {"label": "侧辫"},
	"t_twin_braids": {"label": "双辫"},
	"t_bun": {"label": "丸子"},
	"t_topknot": {"label": "发髻"},
	"t_half_up": {"label": "半扎"},
	"t_dreads": {"label": "脏辫"},
	"t_long_braid": {"label": "及腰长辫"},
	"t_fishtail": {"label": "鱼骨辫"},
	"t_crown_braid": {"label": "环绕编发"},
}

## ── 配件槽（独立挂载）：发夹/发绳/发带 ──
const ACCESSORY_TYPES := {
	"a_none": {"label": "无"},
	"a_clip": {"label": "发夹"},
	"a_band": {"label": "发带"},
	"a_ribbon": {"label": "发绳"},
}

## 预设 = 五个槽位各选一型（可被 override 局部替换）
const PRESETS := {
	"hair_shaved": {"cap": "cap_round", "fringe": "f_none", "side": "s_undercut",
		"back": "b_short", "tail": "t_none", "bald": true},
	"hair_shaved_scar": {"cap": "cap_round", "fringe": "f_none", "side": "s_undercut",
		"back": "b_short", "tail": "t_none", "bald": true},
	"hair_crew_fade": {"cap": "cap_round", "fringe": "f_none", "side": "s_short",
		"back": "b_short", "tail": "t_none"},
	"hair_buzz_grey": {"cap": "cap_round", "fringe": "f_none", "side": "s_short",
		"back": "b_short", "tail": "t_none"},
	"hair_undercut": {"cap": "cap_round", "fringe": "f_none", "side": "s_undercut",
		"back": "b_short", "tail": "t_none"},
	"hair_undercut_pompadour": {"cap": "cap_swept", "fringe": "f_none",
		"side": "s_undercut", "back": "b_short", "tail": "t_none"},
	"hair_crop": {"cap": "cap_round", "fringe": "f_thick", "side": "s_short",
		"back": "b_short", "tail": "t_none"},
	"hair_grey_streak": {"cap": "cap_round", "fringe": "f_side", "side": "s_short",
		"back": "b_short", "tail": "t_none"},
	"hair_bowl": {"cap": "cap_flat", "fringe": "f_thick", "side": "s_short",
		"back": "b_short", "tail": "t_none"},
	"hair_bob": {"cap": "cap_round", "fringe": "f_thick", "side": "s_medium",
		"back": "b_short", "tail": "t_none"},
	"hair_slick_back": {"cap": "cap_swept", "fringe": "f_none", "side": "s_short",
		"back": "b_short", "tail": "t_none"},
	"hair_curly": {"cap": "cap_round", "fringe": "f_wispy", "side": "s_short",
		"back": "b_short", "tail": "t_none", "volume": 0.024},
	"hair_part": {"cap": "cap_round", "fringe": "f_center", "side": "s_medium",
		"back": "b_medium", "tail": "t_none"},
	"hair_messy_medium": {"cap": "cap_round", "fringe": "f_wispy", "side": "s_medium",
		"back": "b_medium", "tail": "t_none"},
	"hair_tied_low": {"cap": "cap_round", "fringe": "f_side", "side": "s_medium",
		"back": "b_medium", "tail": "t_low_tail"},
	"hair_ponytail": {"cap": "cap_round", "fringe": "f_none", "side": "s_medium",
		"back": "b_medium", "tail": "t_ponytail"},
	"hair_bun": {"cap": "cap_round", "fringe": "f_none", "side": "s_medium",
		"back": "b_medium", "tail": "t_bun"},
	"hair_topknot": {"cap": "cap_round", "fringe": "f_none", "side": "s_medium",
		"back": "b_medium", "tail": "t_topknot"},
	"hair_afro": {"cap": "cap_round", "fringe": "f_none", "side": "s_medium",
		"back": "b_medium", "tail": "t_none", "volume": 0.030},
	"hair_long_straight": {"cap": "cap_round", "fringe": "f_center", "side": "s_long",
		"back": "b_waist", "tail": "t_none"},
	"hair_long_wavy": {"cap": "cap_round", "fringe": "f_wispy", "side": "s_long",
		"back": "b_waist", "tail": "t_none", "wave": 0.006},
	"hair_side_part_long": {"cap": "cap_round", "fringe": "f_side", "side": "s_long",
		"back": "b_chest", "tail": "t_none"},
	"hair_braid": {"cap": "cap_round", "fringe": "f_center", "side": "s_medium",
		"back": "b_chest", "tail": "t_side_braid"},
	"hair_long_braid": {"cap": "cap_round", "fringe": "f_center", "side": "s_long",
		"back": "b_waist", "tail": "t_side_braid"},
	"hair_twin_braids": {"cap": "cap_round", "fringe": "f_center", "side": "s_medium",
		"back": "b_chest", "tail": "t_twin_braids"},
	"hair_half_up": {"cap": "cap_round", "fringe": "f_center", "side": "s_long",
		"back": "b_waist", "tail": "t_half_up"},
	"hair_dreads": {"cap": "cap_round", "fringe": "f_wispy", "side": "s_long",
		"back": "b_chest", "tail": "t_dreads"},
	"hair_floor": {"cap": "cap_round", "fringe": "f_center", "side": "s_long",
		"back": "b_floor", "tail": "t_none"},
	"hair_ahoge": {"cap": "cap_round", "fringe": "f_ahoge", "side": "s_short",
		"back": "b_medium", "tail": "t_none"},
	"hair_hood": {"headwear": true},
	"hair_headscarf": {"headwear": true},
	"hair_kerchief": {"headwear": true},
}

const HW := 0.088
const FACE_Z := 0.100
const BACK_Z := -0.096

static func is_headwear(style_id: String) -> bool:
	return bool((PRESETS.get(style_id, {}) as Dictionary).get("headwear", false))

static func tier_of(style_id: String) -> Dictionary:
	var p: Dictionary = PRESETS.get(style_id, {})
	var b := str(p.get("back", "b_short"))
	return TIERS.get(str((BACK_TYPES.get(b, {}) as Dictionary).get("tier", "short")),
		TIERS["short"])

## 生成整套头发（预设 + 局部覆盖）
static func build(style_id: String, overrides: Dictionary = {}) -> Array:
	var p: Dictionary = (PRESETS.get(style_id, {}) as Dictionary).duplicate(true)
	for k in overrides:
		p[str(k)] = overrides[k]
	if p.is_empty() or bool(p.get("headwear", false)):
		return []
	var out: Array = []
	if bool(p.get("bald", false)):
		return out
	out.append_array(_cap_layer(p))
	out.append_array(_side_layer(p))
	out.append_array(_back_layer(p))
	out.append_array(_fringe_layer(p))
	out.append_array(_tail_layer(p, str(p.get("tail", "t_none"))))
	out.append_array(_accessory_layer(p))
	out.append_array(_ear_wisps_layer(p))
	if float(p.get("volume", 0.0)) > 0.0:
		out.append_array(_afro_layer(p))
	return out

## 只生成某一个槽位（用于分件拆解图与型表）
static func build_slot(style_id: String, slot: String, overrides: Dictionary = {}) -> Array:
	var p: Dictionary = (PRESETS.get(style_id, {}) as Dictionary).duplicate(true)
	for k in overrides:
		p[str(k)] = overrides[k]
	if p.is_empty() or bool(p.get("headwear", false)) or bool(p.get("bald", false)):
		return []
	match slot:
		"cap": return _cap_layer(p)
		"fringe": return _fringe_layer(p)
		"side": return _side_layer(p)
		"back": return _back_layer(p)
		"tail": return _tail_layer(p, str(p.get("tail", "t_none")))
		"accessory": return _accessory_layer(p)
		_: return []

## 槽位值是"型编号字符串"（如 b_waist / s_long），要先经型表解析出长度档。
static func _tier_for(p: Dictionary, key: String, fallback: String) -> Dictionary:
	var table: Dictionary = BACK_TYPES
	if key == "side":
		table = SIDE_TYPES
	elif key == "tail":
		table = TAIL_TYPES
	var type_id := str(p.get(key, ""))
	var cfg: Dictionary = table.get(type_id, {})
	var tname := str(cfg.get("tier", fallback))
	return TIERS.get(tname, TIERS[fallback])

## 顶盖：3x3 穹顶，角格内收；分缝来自刘海型
static func _cap_layer(p: Dictionary) -> Array:
	var back_t: Dictionary = _tier_for(p, "back", "short")
	var y: float = float(back_t.cap_y)
	var hh: float = float(back_t.cap_h)
	var cap_cfg: Dictionary = CAP_TYPES.get(str(p.get("cap", "cap_round")), CAP_TYPES["cap_round"])
	var corner: float = float(cap_cfg.corner)
	var crown: float = float(cap_cfg.crown)
	var fringe_cfg: Dictionary = FRINGE_TYPES.get(str(p.get("fringe", "f_none")), {})
	var parting := str(fringe_cfg.get("parting", "none"))
	# 顶盖必须明显高出颅骨：半宽 1.14×、半深 0.106、前缘再推 8mm，
	# 否则整块会被面部平面挡住，只剩颅顶一小角可见。
	var hw: float = HW * 1.17
	var hd: float = 0.134
	var cw: float = 2.0 * hw / 3.0
	var cd: float = 2.0 * hd / 3.0
	var cells: Array = []
	for iu in [-1, 0, 1]:
		for iv in [-1, 0, 1]:
			var u := float(iu)
			var v := float(iv)
			var rim: float = (absf(u) + absf(v)) * 0.5
			var shrink: float = 1.0 - corner * rim
			var top_y: float = y + hh * (crown - 0.26 * rim)
			var bot_y: float = y - hh * 0.44
			cells.append({"dx": u * hw * 0.667, "dy": (top_y + bot_y) * 0.5,
				"dz": 0.016 + v * hd * 0.667,
				"sx": cw * shrink, "sy": maxf(0.012, top_y - bot_y), "sz": cd * shrink,
				"token": "hair"})
	# 顶部收口：叠一块更窄的顶层，让轮廓收成弧而不是方板
	cells.append({"dx": 0.0, "dy": y + hh * 0.64, "dz": 0.010,
		"sx": cw * 0.55, "sy": hh * 0.30, "sz": cd * 0.55, "token": "hair"})
	cells.append({"dx": 0.0, "dy": y - hh * 0.20, "dz": FACE_Z - 0.002,
		"sx": hw * 1.80, "sy": hh * 0.40, "sz": 0.050, "token": "hair"})
	cells.append({"dx": 0.0, "dy": y - hh * 0.12, "dz": BACK_Z - 0.014,
		"sx": hw * 1.90, "sy": hh * 1.30, "sz": 0.092, "token": "hair"})
	var sweep: float = float(cap_cfg.get("sweep", 0.0))
	if sweep > 0.0:
		cells.append({"dx": 0.0, "dy": y + hh * 0.30, "dz": BACK_Z + 0.030,
			"sx": hw * 1.60, "sy": hh * 0.50, "sz": 0.070, "token": "hair",
			"rot": Vector3(-sweep * 400.0, 0.0, 0.0)})
	if parting == "none":
		return cells
	var gap := 0.009
	var px := 0.028 if parting == "side" else 0.0
	var out: Array = []
	for b in cells:
		var bd: Dictionary = b
		var bw: float = float(bd.sx)
		var cx: float = float(bd.dx)
		var le0: float = cx - bw * 0.5
		var re0: float = cx + bw * 0.5
		var le: float = minf(re0, px - gap * 0.5)
		if le - le0 > 0.005:
			out.append({"dx": (le0 + le) * 0.5, "dy": float(bd.dy), "dz": float(bd.dz),
				"sx": le - le0, "sy": float(bd.sy), "sz": float(bd.sz),
				"token": str(bd.token)})
		var rs: float = maxf(le0, px + gap * 0.5)
		if re0 - rs > 0.005:
			out.append({"dx": (rs + re0) * 0.5, "dy": float(bd.dy), "dz": float(bd.dz),
				"sx": re0 - rs, "sy": float(bd.sy), "sz": float(bd.sz),
				"token": str(bd.token)})
	out.append({"dx": px, "dy": y - hh * 0.05, "dz": 0.004, "sx": gap * 1.5,
		"sy": hh * 0.95, "sz": 0.120, "token": "hair_dark"})
	return out

## 鬓角：发幕 + 太阳穴 + 鬓角前角 + 表面发束
static func _side_layer(p: Dictionary) -> Array:
	var cfg: Dictionary = SIDE_TYPES.get(str(p.get("side", "s_short")), SIDE_TYPES["s_short"])
	if bool(cfg.get("none", false)):
		return []
	var t: Dictionary = TIERS.get(str(cfg.get("tier", "short")), TIERS["short"])
	var top: float = float(t.side_top)
	var sb: float = float(t.side_bottom)
	var width: float = float(t.side_w)
	var span: float = maxf(0.03, top - sb)
	var cols: int = maxi(3, int(t.cols) / 2)
	var out: Array = []
	for sd in [-1.0, 1.0]:
		out.append({"dx": float(sd) * (HW * 1.04), "dy": top - span * 0.5,
			"dz": -0.034, "sx": width * 0.94, "sy": span, "sz": 0.118, "token": "hair",
			"rot": Vector3(0.0, 0.0, float(sd) * 4.0)})
		out.append({"dx": float(sd) * (HW * 1.02), "dy": top - span * 0.32,
			"dz": 0.030, "sx": width * 0.70, "sy": span * 0.62, "sz": 0.070,
			"token": "hair"})
		out.append({"dx": float(sd) * (HW * 1.11), "dy": top - 0.052,
			"dz": 0.050, "sx": width * 0.68, "sy": 0.095, "sz": 0.062,
			"token": "hair_dark"})
		for i in range(cols):
			var hh := absi((str(p.get("id", "s")) + "s" + str(sd) + str(i)).hash())
			var u := (float(i) + 0.5) / float(cols)
			var zz: float = -0.086 + u * 0.104
			var up_h: float = span * 0.55
			var lo_h: float = span * 0.45 * (0.80 + 0.14 * float(hh % 4))
			var xx: float = float(sd) * (HW * 1.05 + 0.0012 * float(hh % 3))
			out.append({"dx": xx, "dy": top - up_h * 0.5, "dz": zz,
				"sx": width * 0.52, "sy": up_h, "sz": 0.034, "token": "hair"})
			out.append({"dx": xx + float(sd) * 0.003, "dy": top - up_h - lo_h * 0.5,
				"dz": zz - 0.004, "sx": width * 0.38, "sy": lo_h, "sz": 0.030,
				"token": "hair" if i % 2 == 0 else "hair_dark",
				"rot": Vector3(0.0, 0.0, float(sd) * (2.0 + float(hh % 4)))})
	return out

## 后发：连续发幕 + 分层发束（拼接错位）
static func _back_layer(p: Dictionary) -> Array:
	var t: Dictionary = _tier_for(p, "back", "short")
	var out: Array = []
	var top: float = float(t.cap_y) - 0.020
	var bottom: float = float(t.bottom)
	var layers: int = maxi(1, int(t.layers))
	var cols: int = maxi(3, int(t.cols))
	var bw: float = float(t.back_w)
	var spread: float = float(t.spread)
	var drift: float = float(t.drift)
	var wave: float = float(p.get("wave", 0.0))
	for li in range(layers):
		var lf := float(li) / maxf(1.0, float(layers - 1)) if layers > 1 else 0.0
		var zz: float = BACK_Z - 0.006 - lf * 0.026
		var narrow: float = 1.0 - lf * 0.16
		var curtain_bottom: float = bottom * 0.96
		var curtain_h: float = maxf(0.02, top - curtain_bottom)
		# 发幕拆成 3 段逐渐收窄的锥形，避免整块平板读成"盒子"
		var seg_n := 3
		for si in range(seg_n):
			var sf: float = float(si) / float(seg_n)
			var seg_h: float = curtain_h / float(seg_n) * 1.14
			var seg_w: float = bw * narrow * 1.04 * (1.0 - sf * 0.18)
			out.append({"dx": 0.0,
				"dy": top - curtain_h * sf - seg_h * 0.5,
				"dz": zz + 0.012 - sf * 0.006,
				"sx": seg_w, "sy": seg_h, "sz": 0.036 - sf * 0.004,
				"token": "hair" if (li + si) % 2 == 0 else "hair_dark"})
		for i in range(cols):
			var hh := absi((str(p.get("id", "b")) + "b" + str(li) + str(i)).hash())
			var u := (float(i) + 0.5) / float(cols) - 0.5
			var splice: float = (0.5 / float(cols)) * bw if (i % 3 == 1) else 0.0
			var xx: float = u * bw * narrow + splice
			var len_k: float = 0.86 + float(hh % 13) * 0.022
			var y1: float = bottom * len_k + 0.02 * float(hh % 4)
			var span_y: float = top - y1
			if span_y <= 0.02:
				continue
			var up_h: float = span_y * 0.55
			var lo_h: float = span_y * 0.45
			var w_up: float = (bw / float(cols)) * 1.02
			var w_lo: float = w_up * (0.72 if span_y > 0.18 else 0.86)
			var x_up: float = xx * (1.0 + lf * 0.10)
			var x_lo: float = xx * (1.0 + lf * 0.10) + signf(xx) * spread * 0.6
			var rot := Vector3(0.0, 0.0, 0.0)
			if wave > 0.0:
				rot = Vector3(0.0, float((hh % 7) - 3) * 2.2, float((hh % 5) - 2) * 2.6)
			out.append({"dx": x_up, "dy": top - up_h * 0.5, "dz": zz,
				"sx": w_up, "sy": up_h, "sz": 0.048, "token": "hair", "rot": rot})
			out.append({"dx": x_lo, "dy": top - up_h - lo_h * 0.5, "dz": zz + drift * 0.5,
				"sx": w_lo, "sy": lo_h, "sz": 0.040,
				"token": "hair" if (i + li) % 3 != 0 else "hair_dark", "rot": rot})
			# 发缕：每束表面再叠 2 根更细的发缕，让长发读成"缕"而不是整块
			for k2 in range(2):
				var hk := absi((str(p.get("id", "b")) + "l" + str(li) + str(i)
					+ str(k2)).hash())
				var lu: float = (float(k2) + 0.5) * 0.5 - 0.25
				var lx: float = x_up + lu * w_up
				var lz: float = zz + 0.030 + 0.004 * float(hk % 3)
				var lh: float = span_y * (0.62 + 0.07 * float(hk % 4))
				out.append({"dx": lx, "dy": top - lh * 0.5 - 0.006, "dz": lz,
					"sx": w_up * 0.20, "sy": lh, "sz": 0.014,
					"token": "hair" if k2 == 0 else "hair_dark",
					"rot": rot + Vector3(0.0, 0.0, float((hk % 5) - 2) * 1.8)})
	return out

## 刘海：8 型 + 呆毛，全部在眉上，允许斜放
static func _fringe_layer(p: Dictionary) -> Array:
	var kind := str(p.get("fringe", "f_none"))
	var cfg: Dictionary = FRINGE_TYPES.get(kind, {})
	if cfg.is_empty() or cfg.size() <= 2 and not cfg.has("y"):
		return []
	var y: float = float(cfg.get("y", 0.20))
	var hh: float = float(cfg.get("h", 0.03))
	var w: float = float(cfg.get("w", 0.16))
	# 刘海必须明确浮在额前：前缘抬到约 0.126（颅骨前表面约 0.104）
	var dz: float = float(cfg.get("dz", 0.096)) + 0.010
	var d: float = float(cfg.get("d", 0.032)) + 0.012
	var out: Array = []
	match kind:
		"f_thick", "f_overbrow":
			out.append({"dx": 0.0, "dy": y, "dz": dz, "sx": w, "sy": hh, "sz": d,
				"token": "hair"})
			out.append({"dx": 0.0, "dy": y - hh * 0.5, "dz": dz + 0.004,
				"sx": w * 0.94, "sy": hh * 0.5, "sz": d * 0.8, "token": "hair_dark",
				"rot": Vector3(0.0, 0.0, -3.0)})
		"f_short_round":
			out.append({"dx": 0.0, "dy": y, "dz": dz - 0.004, "sx": w, "sy": hh, "sz": d,
				"token": "hair", "rot": Vector3(0.0, 0.0, 0.0)})
			for sd in [-1.0, 1.0]:
				out.append({"dx": float(sd) * w * 0.44, "dy": y - hh * 0.35,
					"dz": dz + 0.002, "sx": w * 0.30, "sy": hh * 0.9, "sz": d * 0.9,
					"token": "hair", "rot": Vector3(0.0, 0.0, float(sd) * 10.0)})
		"f_side":
			var tilt: float = float(cfg.get("tilt", 0.010))
			out.append({"dx": -w * 0.28, "dy": y + tilt * 0.5, "dz": dz,
				"sx": w, "sy": hh, "sz": d, "token": "hair",
				"rot": Vector3(0.0, 0.0, 9.0)})
			out.append({"dx": w * 0.46, "dy": y - tilt * 0.5, "dz": dz - 0.004,
				"sx": w * 0.42, "sy": hh * 0.84, "sz": d * 0.9, "token": "hair",
				"rot": Vector3(0.0, 0.0, -6.0)})
		"f_center":
			var gap: float = float(cfg.get("gap", 0.014))
			for sd2 in [-1.0, 1.0]:
				out.append({"dx": float(sd2) * (gap * 0.5 + w * 0.5), "dy": y, "dz": dz,
					"sx": w, "sy": hh, "sz": d, "token": "hair",
					"rot": Vector3(0.0, 0.0, float(sd2) * 6.0)})
			out.append({"dx": 0.0, "dy": y + hh * 0.30, "dz": dz - 0.008,
				"sx": gap * 1.4, "sy": hh * 0.7, "sz": d * 0.6, "token": "hair_dark"})
		"f_long_two":
			var gap2: float = float(cfg.get("gap", 0.020))
			var drop: float = float(cfg.get("drop", -0.130))
			for sd3 in [-1.0, 1.0]:
				out.append({"dx": float(sd3) * (gap2 * 0.5 + w * 0.5), "dy": y, "dz": dz,
					"sx": w, "sy": hh, "sz": d, "token": "hair",
					"rot": Vector3(0.0, 0.0, float(sd3) * 7.0)})
				# 两缕垂到下巴
				out.append({"dx": float(sd3) * (gap2 * 0.5 + w * 0.5), "dy": drop * 0.5,
					"dz": dz - 0.006, "sx": w * 0.62, "sy": absf(drop), "sz": d * 0.8,
					"token": "hair", "rot": Vector3(0.0, 0.0, float(sd3) * 3.0)})
		"f_wispy":
			var count: int = int(cfg.get("count", 5))
			var gap3: float = float(cfg.get("gap", 0.009))
			var span := w * float(count) + gap3 * float(count - 1)
			for i in range(count):
				var off := -span * 0.5 + (w + gap3) * (float(i) + 0.5)
				var vv := float((i * 37) % 5) * 0.0014
				out.append({"dx": off, "dy": y + vv - 0.002, "dz": dz,
					"sx": w, "sy": hh * (0.76 + 0.12 * float(i % 3)), "sz": d,
					"token": "hair", "rot": Vector3(0.0, 0.0, float((i % 3) - 1) * 8.0)})
		"f_ahoge":
			out.append({"dx": 0.0, "dy": y, "dz": dz, "sx": w, "sy": hh, "sz": d,
				"token": "hair"})
			# 呆毛/进气口：两根向上翘起的发丝（根在颅顶，向上外翻）
			var back_t2: Dictionary = _tier_for(p, "back", "short")
			var cap_y2: float = float(back_t2.cap_y)
			for sd4 in [-1.0, 1.0]:
				out.append({"dx": float(sd4) * 0.020, "dy": cap_y2 + 0.062,
					"dz": 0.006, "sx": 0.016, "sy": 0.070, "sz": 0.020,
					"token": "hair", "rot": Vector3(0.0, 0.0, float(sd4) * 24.0)})
				out.append({"dx": float(sd4) * 0.034, "dy": cap_y2 + 0.104,
					"dz": 0.004, "sx": 0.012, "sy": 0.048, "sz": 0.016,
					"token": "hair", "rot": Vector3(0.0, 0.0, float(sd4) * 40.0)})
		_:
			pass
	return out

## 尾巴
static func _tail_layer(p: Dictionary, kind: String) -> Array:
	if kind == "" or kind == "t_none":
		return []
	var t: Dictionary = _tier_for(p, "back", "short")
	var out: Array = []
	var cap_y: float = float(t.cap_y)
	match kind:
		"t_ponytail":
			var base_y := cap_y - 0.060
			for i in range(4):
				var f := float(i) / 3.0
				out.append({"dx": 0.0, "dy": base_y - f * 0.150 - 0.030,
					"dz": BACK_Z - 0.040 - f * 0.022,
					"sx": 0.078 - f * 0.016, "sy": 0.090, "sz": 0.066 - f * 0.012,
					"token": "hair", "rot": Vector3(12.0 + f * 8.0, 0.0, 0.0)})
		"t_low_tail":
			var b2 := cap_y - 0.140
			for i in range(3):
				var f2 := float(i) / 2.0
				out.append({"dx": 0.0, "dy": b2 - f2 * 0.110, "dz": BACK_Z - 0.030,
					"sx": 0.070 - f2 * 0.014, "sy": 0.085, "sz": 0.056,
					"token": "hair", "rot": Vector3(6.0, 0.0, 0.0)})
		"t_side_braid":
			var by := cap_y - 0.120
			for i in range(7):
				var f3 := float(i) / 6.0
				out.append({"dx": 0.070 + f3 * 0.012, "dy": by - f3 * 0.240,
					"dz": BACK_Z - 0.010 - f3 * 0.010,
					"sx": 0.052 - f3 * 0.012, "sy": 0.044, "sz": 0.050 - f3 * 0.010,
					"token": "hair" if i % 2 == 0 else "hair_dark",
					"rot": Vector3(0.0, 0.0, 5.0 + f3 * 6.0)})
		"t_twin_braids":
			for sd in [-1.0, 1.0]:
				for i in range(7):
					var f4 := float(i) / 6.0
					out.append({"dx": float(sd) * (0.086 + f4 * 0.008),
						"dy": cap_y - 0.130 - f4 * 0.230, "dz": BACK_Z + 0.006,
						"sx": 0.044 - f4 * 0.010, "sy": 0.042, "sz": 0.042 - f4 * 0.008,
						"token": "hair" if i % 2 == 0 else "hair_dark",
						"rot": Vector3(0.0, 0.0, float(sd) * (5.0 + f4 * 4.0))})
		"t_bun":
			for i in range(4):
				var f5 := float(i) / 3.0
				out.append({"dx": 0.0, "dy": cap_y + 0.028 + f5 * 0.052,
					"dz": -0.066 - f5 * 0.006,
					"sx": 0.104 - f5 * 0.048, "sy": 0.040, "sz": 0.104 - f5 * 0.048,
					"token": "hair" if i < 3 else "hair_dark"})
		"t_topknot":
			for i in range(4):
				var f6 := float(i) / 3.0
				out.append({"dx": 0.0, "dy": cap_y + 0.034 + f6 * 0.048,
					"dz": -0.030 - f6 * 0.004,
					"sx": 0.090 - f6 * 0.044, "sy": 0.038, "sz": 0.090 - f6 * 0.044,
					"token": "hair" if i < 3 else "hair_dark"})
		"t_half_up":
			out.append({"dx": 0.0, "dy": cap_y + 0.024, "dz": -0.076,
				"sx": 0.078, "sy": 0.048, "sz": 0.074, "token": "hair"})
			out.append({"dx": 0.0, "dy": cap_y + 0.050, "dz": -0.074,
				"sx": 0.056, "sy": 0.034, "sz": 0.054, "token": "hair"})
		"t_dreads":
			for i in range(9):
				var sd2: float = -1.0 if i % 2 == 0 else 1.0
				var f7 := float(i % 5) / 4.0
				out.append({"dx": sd2 * (0.054 + f7 * 0.040),
					"dy": cap_y - 0.180 - f7 * 0.180, "dz": BACK_Z - 0.004 - f7 * 0.010,
					"sx": 0.024, "sy": 0.190, "sz": 0.026, "token": "hair_dark",
					"rot": Vector3(float(i % 3 - 1) * 5.0, 0.0, sd2 * (4.0 + f7 * 5.0))})
		"t_long_braid":
			# 从后脑顶一路编到腰际：14 段，左右交替收窄
			for i in range(14):
				var f8 := float(i) / 13.0
				var sw := 0.058 - f8 * 0.030
				out.append({"dx": sin(f8 * 5.2) * 0.010,
					"dy": cap_y - 0.100 - f8 * 0.520,
					"dz": BACK_Z - 0.020 - f8 * 0.014,
					"sx": sw, "sy": 0.052 - f8 * 0.014, "sz": sw * 0.92,
					"token": "hair" if i % 2 == 0 else "hair_dark",
					"rot": Vector3(0.0, 0.0, sin(f8 * 6.0) * 6.0)})
		"t_fishtail":
			# 鱼骨辫：更窄、更多段、交错更密
			for i in range(18):
				var f9 := float(i) / 17.0
				var sw2 := 0.042 - f9 * 0.024
				out.append({"dx": (0.009 if i % 2 == 0 else -0.009),
					"dy": cap_y - 0.120 - f9 * 0.430,
					"dz": BACK_Z - 0.024,
					"sx": sw2, "sy": 0.036, "sz": sw2 * 0.86,
					"token": "hair" if i % 2 == 0 else "hair_dark",
					"rot": Vector3(0.0, 0.0, (7.0 if i % 2 == 0 else -7.0))})
		"t_crown_braid":
			# 环绕编发：贴着头顶一圈的辫子
			for i in range(10):
				var ang3 := TAU * float(i) / 10.0
				out.append({"dx": sin(ang3) * 0.086, "dy": cap_y + 0.020,
					"dz": cos(ang3) * 0.090,
					"sx": 0.040, "sy": 0.030, "sz": 0.040,
					"token": "hair" if i % 2 == 0 else "hair_dark",
					"rot": Vector3(0.0, rad_to_deg(ang3), 4.0)})
		_:
			pass
	return out

## 配件（独立挂载槽）
static func _accessory_layer(p: Dictionary) -> Array:
	var kind := str(p.get("accessory", "a_none"))
	if kind == "" or kind == "a_none":
		return []
	var t: Dictionary = _tier_for(p, "back", "short")
	var cap_y: float = float(t.cap_y)
	var out: Array = []
	match kind:
		"a_clip":
			out.append({"dx": -0.058, "dy": cap_y + 0.020, "dz": 0.086,
				"sx": 0.020, "sy": 0.026, "sz": 0.010, "token": "trim",
				"rot": Vector3(0.0, 0.0, 18.0)})
		"a_band":
			out.append({"dx": 0.0, "dy": cap_y + 0.004, "dz": -0.004,
				"sx": HW * 2.10, "sy": 0.016, "sz": 0.200, "token": "trim"})
		"a_ribbon":
			for sd in [-1.0, 1.0]:
				out.append({"dx": float(sd) * 0.062, "dy": cap_y - 0.010, "dz": -0.084,
					"sx": 0.030, "sy": 0.040, "sz": 0.014, "token": "trim",
					"rot": Vector3(0.0, 0.0, float(sd) * 22.0)})
		_:
			pass
	return out

static func _ear_wisps_layer(p: Dictionary) -> Array:
	var t: Dictionary = _tier_for(p, "back", "short")
	var out: Array = []
	var y: float = float(t.side_top) - 0.020
	var seed := str(p.get("id", "w"))
	for sd in [-1.0, 1.0]:
		var hh := absi((seed + "w" + str(sd)).hash())
		out.append({"dx": float(sd) * (HW * 0.94), "dy": y - 0.004, "dz": 0.082,
			"sx": 0.012, "sy": 0.030 + float(hh % 5) * 0.004, "sz": 0.018,
			"token": "hair_dark",
			"rot": Vector3(0.0, 0.0, float(sd) * (7.0 + float(hh % 6) * 1.5))})
	return out

static func _afro_layer(p: Dictionary) -> Array:
	var t: Dictionary = _tier_for(p, "back", "short")
	var cap_y: float = float(t.cap_y)
	var out: Array = []
	for i in range(10):
		var ang := float(i) * TAU / 10.0
		out.append({"dx": cos(ang) * 0.066, "dy": cap_y + 0.026 + sin(ang * 2.0) * 0.012,
			"dz": sin(ang) * 0.066,
			"sx": 0.092, "sy": 0.092, "sz": 0.092, "token": "hair"})
	return out