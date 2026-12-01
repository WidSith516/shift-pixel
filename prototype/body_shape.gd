extends RefCounted
## 人体几何：按解剖比例与截面轮廓生成，而不是"一根方条"。
##
## 为什么重写：之前躯干是 **一个盒子**、四肢各是 **一个盒子**，
## 所以无论体素多细，出来都是一根方条——细节全部来自表面噪声，不是形体。
## 现在改成"沿骨轴堆截面"：每一段给一个半径/宽深，堆出胸腰臀的凹凸、小腿的鼓包、
## 三角肌的圆角。体素只是把这些截面栅格化，形体本身来自这里。
##
## 单位：米。站立总高 = 1.72。
## 坐标系：Y 向上，+Z 朝前（脸朝 +Z），+X 朝角色自己的右手。

const H := 1.72
const WARDROBE = preload("res://avatar_wardrobe.gd")
const HAIRGEN = preload("res://avatar_hair.gd")

# ── 纵向关键高度（占身高的比例来自常见人体比例，取整到厘米）──
const Y_ANKLE := 0.085
const Y_KNEE := 0.520
const Y_HIP := 1.010
const Y_WAIST := 1.120
const Y_CHEST := 1.280
const Y_SHOULDER := 1.370
## 肩线：躯干、三角肌、斜方肌、上臂**共用这一条顶线**。
## 之前各自往上冒 1~3cm，肩就鼓成"包"并高过手臂，看着像缩着肩膀。
const SHOULDER_TOP := 1.384
const Y_NECK := 1.432
const Y_HEAD_BOTTOM := 1.462
const Y_HEAD_TOP := 1.700

# ── 横向尺寸（半宽 / 半深）──
const SHOULDER_HALF := 0.182
const CHEST_HALF := 0.150
const CHEST_DEPTH := 0.118
const WAIST_HALF := 0.133
const WAIST_DEPTH := 0.099
const HIP_HALF := 0.166
const HIP_DEPTH := 0.118

# ── 关节位置（骨骼挂点）──
const HIP_X := 0.088
const SHOULDER_X := 0.196
const ELBOW_Y := 1.115
const WRIST_Y := 0.862

## 截面控制点：y → [半宽, 半深]。中间线性插值，得到胸腰臀的凹凸。
const TORSO_PROFILE := [
	[0.930, 0.182, 0.126],  # 髋（最宽，骨盆）
	[0.985, 0.170, 0.118],  # 髋上沿
	[1.040, 0.146, 0.104],  # 腰下
	[1.075, 0.132, 0.096],  # 腰（最细）——与髋差 5cm，剪影才读得出来
	[1.130, 0.150, 0.106],
	[1.190, 0.170, 0.116],  # 肋
	[1.250, 0.180, 0.122],  # 胸
	[1.310, 0.182, 0.120],
	[1.360, 0.194, 0.112],  # 上胸/肩带
	[1.405, 0.214, 0.102],  # 肩
]

## 腿部半径控制点：y → 半径。膝盖收、小腿肚鼓、踝最细。
const LEG_PROFILE := [
	[0.930, 0.082],
	[0.860, 0.080],
	[0.760, 0.076],
	[0.660, 0.070],
	[0.560, 0.064],
	[0.475, 0.058],  # 膝
	[0.420, 0.062],  # 小腿肚起
	[0.360, 0.064],  # 小腿肚最鼓
	[0.280, 0.056],
	[0.190, 0.045],
	[0.085, 0.038],  # 踝
]

## 手臂半径控制点：肩三角肌 → 肘 → 腕。
const ARM_PROFILE := [
	[1.405, 0.053],  # 三角肌
	[1.360, 0.050],
	[1.300, 0.046],
	[1.230, 0.043],
	[1.160, 0.041],
	[1.115, 0.039],  # 肘
	[1.070, 0.046],  # 前臂起
	[1.000, 0.043],
	[0.930, 0.038],
	[0.880, 0.034],  # 腕
]

## 轮廓是"从高到低"排列的（y 递减）。所以：
##   高于第一个控制点 → 取第一个值；低于最后一个 → 取最后一个值。
## 之前写反了（用 y <= first），导致所有腿部截面都返回髋部半径，
## 于是整条腿是一个等粗的方柱——这正是"一根方条"的直接原因之一。
static func _lerp_profile(profile: Array, y: float) -> float:
	# 控制点是按"旧比例"写死的绝对高度；骨骼比例调整后（腿加长、颈缩短）
	# 必须把查询高度映射回控制点区间，否则会全部落在钳制端、腿变成等粗方柱。
	var n := profile.size()
	var top: float = float(profile[0][0])
	var bot: float = float(profile[n - 1][0])
	var yy := _remap(y, Y_ANKLE, Y_HIP, bot, top)
	if yy >= top:
		return float(profile[0][1])
	if yy <= bot:
		return float(profile[n - 1][1])
	for i in range(n - 1):
		var a: float = float(profile[i][0])
		var b: float = float(profile[i + 1][0])
		if yy <= a and yy >= b:
			var t: float = (a - yy) / maxf(a - b, 0.0001)
			return lerpf(float(profile[i][1]), float(profile[i + 1][1]), t)
	return float(profile[n - 1][1])

## 把 v 从 [in_lo, in_hi] 线性映射到 [out_lo, out_hi]（in_hi==in_lo 时返回 out_lo）
static func _remap(v: float, in_lo: float, in_hi: float, out_lo: float, out_hi: float) -> float:
	var span := in_hi - in_lo
	if absf(span) < 0.00001:
		return out_lo
	return out_lo + (v - in_lo) / span * (out_hi - out_lo)

static func _lerp_torso(y: float) -> Array:
	var pts := TORSO_PROFILE
	var top: float = float(pts[pts.size() - 1][0])
	var bot: float = float(pts[0][0])
	var yy := _remap(y, Y_HIP, SHOULDER_TOP, bot, top)
	if yy <= bot:
		return [float(pts[0][1]), float(pts[0][2])]
	if yy >= top:
		return [float(pts[pts.size() - 1][1]), float(pts[pts.size() - 1][2])]
	for i in range(pts.size() - 1):
		var a: float = float(pts[i][0])
		var b: float = float(pts[i + 1][0])
		if yy >= a and yy <= b:
			var t: float = (yy - a) / maxf(b - a, 0.0001)
			return [lerpf(float(pts[i][1]), float(pts[i + 1][1]), t),
				lerpf(float(pts[i][2]), float(pts[i + 1][2]), t)]
	return [float(pts[pts.size() - 1][1]), float(pts[pts.size() - 1][2])]


## 生成一个"人"，返回部件数组：
## 参数化骨架：从 avatar 的比例算出"骨架参数"，骨架与几何共用同一组数字，
## 这样身高/腿长/臂长/肩宽/胯宽变化时关节与部件不会错位。
static func skeleton_params(avatar: Dictionary, body: Dictionary) -> Dictionary:
	var props: Dictionary = avatar.get("proportions", {})
	var h := clampf(float(props.get("height_m", 1.72)) / 1.72, 0.90, 1.10)
	var leg := clampf(float(props.get("leg_h", 0.62)) / 0.62, 0.92, 1.08)
	var arm := clampf(float(props.get("arm_h", 0.57)) / 0.57, 0.92, 1.08)
	var shoulder := clampf(float(props.get("shoulder_mult", 1.0)), 0.90, 1.08)
	var hip := clampf(float(props.get("hip_mult", 1.0)), 0.92, 1.10)
	var limb := clampf(float(props.get("limb_mult", 1.0)), 0.90, 1.10)
	var chest := clampf(float(props.get("chest_mult", 1.0)), 0.92, 1.10)
	# 腰宽：性别差异最容易被看出来的地方（女窄腰、男直腰）
	var waist_mult := 1.0
	var build := clampf(float(body.get("build", avatar.get("build", 1.0))), 0.84, 1.26)
	var sex := str(body.get("sex", avatar.get("sex", "neutral")))
	if sex == "female":
		shoulder *= 0.90
		hip *= 1.10
		chest *= 1.06
		limb *= 0.92
		waist_mult *= 0.93
	elif sex == "male":
		shoulder *= 1.09
		hip *= 0.90
		chest *= 1.05
		limb *= 1.08
		waist_mult *= 1.03
	return {"h": h, "leg": leg, "arm": arm, "shoulder": shoulder, "hip": hip,
		"limb": limb, "chest": chest, "build": build, "sex": sex,
		"waist": clampf(waist_mult, 0.88, 1.12)}

## 由骨架参数生成关节表：躯干按身高、腿/臂按各自段长、肩/胯按宽度缩放。
const ARMPIT_HALF := 0.178
const PALETTE_METAL := Color(0.545, 0.592, 0.600)

## 每套服装一套色阶：布料 / 裤子 / 鞋 / 边饰（领口、袖口、下摆用边饰色提亮）。
## 目的：远看能凭颜色认出"这是工装、那是外套、那是围裙"，而不只是深浅不同的灰。
static func outfit_colors(cloth_id: String) -> Dictionary:
	var base := Color(0.33, 0.38, 0.35)
	var trim := Color(0.52, 0.56, 0.50)
	var pants := Color(0.26, 0.28, 0.30)
	# 新增（用户选定）服装的配色
	var extra := {
		"cloth_labcoat": [Color(0.90, 0.90, 0.86), Color(0.62, 0.66, 0.68)],
		"cloth_sweater": [Color(0.62, 0.42, 0.30), Color(0.80, 0.62, 0.44)],
		"cloth_poncho": [Color(0.44, 0.38, 0.50), Color(0.64, 0.56, 0.68)],
		"cloth_uniform": [Color(0.28, 0.32, 0.36), Color(0.58, 0.56, 0.44)],
		"cloth_leather_apron": [Color(0.40, 0.28, 0.20), Color(0.60, 0.46, 0.32)],
		"cloth_scrubs": [Color(0.36, 0.52, 0.54), Color(0.60, 0.72, 0.72)],
		"cloth_hoodie": [Color(0.34, 0.40, 0.46), Color(0.52, 0.58, 0.62)],
		"cloth_shirt_rolled": [Color(0.66, 0.66, 0.60), Color(0.82, 0.82, 0.74)],
		"cloth_quilted_vest": [Color(0.44, 0.46, 0.36), Color(0.62, 0.64, 0.50)],
		"cloth_hi_vis": [Color(0.52, 0.56, 0.30), Color(0.86, 0.86, 0.36)],
		"cloth_cloak_patch": [Color(0.42, 0.36, 0.30), Color(0.58, 0.50, 0.40)],
		"cloth_puffer": [Color(0.30, 0.36, 0.42), Color(0.50, 0.56, 0.62)],
		"cloth_flower_shirt": [Color(0.78, 0.30, 0.34), Color(0.95, 0.78, 0.30)],
		"cloth_circus_stripe": [Color(0.82, 0.20, 0.24), Color(0.96, 0.94, 0.88)],
		"cloth_sequin_cape": [Color(0.42, 0.24, 0.62), Color(0.90, 0.72, 0.30)],
		"cloth_suspenders": [Color(0.34, 0.48, 0.56), Color(0.86, 0.56, 0.20)],
		"cloth_bathrobe": [Color(0.60, 0.44, 0.40), Color(0.88, 0.72, 0.52)],
		"cloth_fringe_poncho": [Color(0.30, 0.56, 0.50), Color(0.94, 0.62, 0.28)],
		"cloth_skirt_pleated": [Color(0.52, 0.36, 0.58), Color(0.86, 0.74, 0.44)],
		"cloth_skirt_long": [Color(0.34, 0.30, 0.42), Color(0.72, 0.62, 0.40)],
		"cloth_skirt_a_line": [Color(0.28, 0.52, 0.58), Color(0.80, 0.72, 0.36)],
		"cloth_dress_floral": [Color(0.76, 0.30, 0.44), Color(0.98, 0.80, 0.34)],
		"cloth_tutu": [Color(0.92, 0.42, 0.62), Color(0.98, 0.86, 0.96)],
		"cloth_dress_slip": [Color(0.36, 0.30, 0.44), Color(0.82, 0.70, 0.44)],
		"cloth_apron_frill": [Color(0.92, 0.90, 0.84), Color(0.62, 0.70, 0.62)],
		"cloth_sash": [Color(0.72, 0.26, 0.30), Color(0.94, 0.76, 0.32)],
		"cloth_scarf": [Color(0.70, 0.34, 0.26), Color(0.94, 0.80, 0.50)],
		"cloth_corsage": [Color(0.90, 0.30, 0.36), Color(0.94, 0.82, 0.34)],
	}
	if extra.has(cloth_id):
		var pair: Array = extra[cloth_id]
		return {"cloth": pair[0], "trim": pair[1], "pants": pants,
			"shoe": (pair[1] as Color).darkened(0.45), "trouser": pants}
	match cloth_id:
		"cloth_jacket":
			base = Color(0.55, 0.47, 0.36); trim = Color(0.72, 0.64, 0.48); pants = Color(0.30, 0.29, 0.31)
		"cloth_coat_long":
			base = Color(0.27, 0.31, 0.38); trim = Color(0.48, 0.55, 0.62); pants = Color(0.22, 0.24, 0.28)
		"cloth_apron":
			base = Color(0.74, 0.70, 0.60); trim = Color(0.42, 0.34, 0.28); pants = Color(0.30, 0.32, 0.34)
		"cloth_layered":
			base = Color(0.45, 0.40, 0.34); trim = Color(0.66, 0.56, 0.44); pants = Color(0.27, 0.27, 0.28)
		"cloth_loose":
			base = Color(0.56, 0.58, 0.50); trim = Color(0.70, 0.72, 0.62); pants = Color(0.32, 0.32, 0.30)
		"cloth_tunic":
			base = Color(0.29, 0.35, 0.47); trim = Color(0.55, 0.63, 0.72); pants = Color(0.24, 0.27, 0.33)
		"cloth_vest":
			base = Color(0.60, 0.47, 0.28); trim = Color(0.78, 0.66, 0.42); pants = Color(0.28, 0.27, 0.25)
		"cloth_overalls":
			base = Color(0.33, 0.40, 0.45); trim = Color(0.62, 0.66, 0.66); pants = Color(0.29, 0.35, 0.40)
		"cloth_coat_short":
			base = Color(0.50, 0.32, 0.27); trim = Color(0.70, 0.50, 0.40); pants = Color(0.26, 0.25, 0.26)
		_:
			base = Color(0.34, 0.40, 0.36); trim = Color(0.55, 0.58, 0.52); pants = Color(0.25, 0.27, 0.29)
	return {"cloth": base, "trim": trim, "trouser": pants, "shoe": pants.darkened(0.35)}

static func rig_spec_for(p: Dictionary) -> Dictionary:
	var spec := rig_spec()
	var h := float(p.get("h", 1.0))
	var leg := float(p.get("leg", 1.0))
	var arm := float(p.get("arm", 1.0))
	var sh := float(p.get("shoulder", 1.0))
	var hip := float(p.get("hip", 1.0))
	for name in spec.keys():
		var info: Dictionary = (spec[name] as Dictionary).duplicate(true)
		var j: Vector3 = info.get("joint", Vector3.ZERO)
		var nm := str(name)
		# 先做全局身高缩放（所有关节都要乘 h），再做段长（腿/臂）与宽度（肩/胯）修正。
		# 之前手臂关节漏乘 h，矮角色会出现"躯干缩了、手臂留在原高度"→ 肩在上、手臂飞出。
		if nm in ["thigh_l", "thigh_r", "shin_l", "shin_r", "foot_l", "foot_r"]:
			j.y = (Y_HIP + (j.y - Y_HIP) * leg) * h
			if nm.begins_with("thigh"):
				j.x *= hip
		elif nm.begins_with("upperarm") or nm.begins_with("forearm") or nm.begins_with("hand"):
			j.y = (Y_SHOULDER + (j.y - Y_SHOULDER) * arm) * h
			j.x *= sh
		else:
			j.y *= h
		info["joint"] = j
		spec[name] = info
	return spec

## 把已经按"标准身材"摆好的部件，按骨架参数做一次局部变换：
## 先随关节平移，再以关节为原点缩放该段长度。这样接缝仍然对齐。
## 顺序必须是：① 全局身高 h 缩放（关节与部件同步）②关节差平移 ③段长（腿/臂）局部缩放。
static func _apply_skeleton(parts: Array, p: Dictionary) -> Array:
	var base := rig_spec()
	var scaled := rig_spec_for(p)
	var h := float(p.get("h", 1.0))
	for prt in parts:
		var d: Dictionary = prt
		var bone := str(d.get("bone", ""))
		if not base.has(bone):
			continue
		var j0: Vector3 = (base[bone] as Dictionary).get("joint", Vector3.ZERO)
		var j1: Vector3 = (scaled[bone] as Dictionary).get("joint", Vector3.ZERO)
		var seg := 1.0
		if bone.begins_with("thigh") or bone.begins_with("shin") or bone.begins_with("foot"):
			seg = float(p.get("leg", 1.0))
		elif bone.begins_with("upperarm") or bone.begins_with("forearm") or bone.begins_with("hand"):
			seg = float(p.get("arm", 1.0))
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var sz: Vector3 = d.get("size", Vector3.ONE * 0.05)
		# ① 全局身高缩放
		var ch := Vector3(c.x, c.y * h, c.z)
		var j0h := Vector3(j0.x, j0.y * h, j0.z)
		# ② 关节差平移（j1 已含 h 与段长/宽度修正）
		ch += (j1 - j0h)
		# ③ 段长局部缩放（腿/臂围绕各自关节）
		ch.y = j1.y + (ch.y - j1.y) * seg
		sz.y *= h * seg
		d["center"] = ch
		d["size"] = sz
	return parts

##   {bone, center, size, color, slot}
## bone 是骨骼名，voxel_rig 会按它把部件挂到对应关节下。
## body：{fatigue, wellness, sick, injured, anger, build} —— build 用于体型倍率。
## 袖子半径：肩部最松、向袖口收敛，肘部有一圈膨胀（布料折叠）
static func _sleeve_r(y: float, r_arm: float, loose: float, bottom: float) -> float:
	var span: float = maxf(0.02, SHOULDER_TOP - bottom)
	var t: float = clampf((SHOULDER_TOP - y) / span, 0.0, 1.0)
	var slack: float = lerpf(0.018, 0.004, t)
	var k: float = (y - ELBOW_Y) / 0.032
	var fold: float = 0.008 * exp(-k * k)
	return r_arm * loose + (slack + fold) * loose


static func build_person(avatar: Dictionary, body: Dictionary, palette: Dictionary) -> Array:
	var parts: Array = []
	# 体型/性别/身高的唯一来源：skeleton_params（骨架与几何共用）
	var params := skeleton_params(avatar, body)
	var build := float(params.build)
	var shoulder_m := float(params.shoulder)
	var hip_m := float(params.hip)
	var limb_m := float(params.limb)
	var chest_m := float(params.chest)
	var sex := str(params.sex)
	var fatigue := clampf(float(body.get("fatigue", 0)) / 100.0, 0.0, 1.0)
	# 体型原型：把"胖瘦一档"扩展成 8 种可辨认的骨架（宽肩/窄肩/驼背/佝偻/不对称…）
	var arch := archetype_for(avatar)
	var arch_p: Dictionary = arch["params"]
	shoulder_m *= float(arch_p.get("shoulder", 1.0))
	hip_m *= float(arch_p.get("hip", 1.0))
	limb_m *= float(arch_p.get("limb", 1.0))
	chest_m *= float(arch_p.get("chest", 1.0))
	build = clampf(build * float(arch_p.get("build", 1.0)), 0.80, 1.30)
	var spine_lean := float(arch_p.get("lean", 0.0))     # 前倾（正值向前）
	var hunch := float(arch_p.get("hunch", 0.0))          # 含胸、颈根前移
	var asym := float(arch_p.get("asym", 0.0))            # 左右不对称（单侧肩低）
	# 体块膨胀参数：按体型/性别/胖瘦算，全部集中在 volume_params() 里，可调
	var vol := volume_params(arch_p, sex, build)

	# 服装独立配色：每套衣服有自己的色阶（远看能分辨），布料颜色不再全靠
	# 环境 palette 决定——那是"所有人都一样灰"的直接原因。
	var cloth_id := str((avatar.get("clothing", {}) as Dictionary).get("id", "cloth_coverall"))
	var outfit := outfit_colors(cloth_id)
	# 肤色：avatar 显式指定优先，否则按文化权重取（8 档），最后才用 palette 兜底
	var skin: Color = skin_tone_for(avatar) if not avatar.has("skin_color") \
		else Color(str(avatar.skin_color))
	if not avatar.has("skin_color") and not avatar.has("culture"):
		skin = palette.get("skin", Color(0.78, 0.65, 0.55))
	# 美型感：对称度 / 五官大小 / 皮肤质感 / 轮廓清晰度 / 眉眼浓度
	var aes := aesthetic_params(avatar)
	# 高饱和档（用户选定）：布料在 HSV 空间提饱和 + 略提明度，
	# 远看能分辨职业/阵营，同时不至于变成荧光塑料。
	var cloth: Color = boost_saturation(outfit.cloth)
	var trouser: Color = boost_saturation(outfit.trouser, 1.10, 1.00)
	var shoe: Color = boost_saturation(outfit.shoe, 1.05, 1.00)
	var trim: Color = boost_saturation(outfit.trim, 1.18, 1.02)
	# 袖子/无袖：影响手臂是布料还是皮肤（背心类必须露手臂）
	var sleeves := bool((avatar.get("clothing", {}) as Dictionary).get("sleeves", true))
	var hair: Color = palette.get("hair", Color(0.14, 0.12, 0.11))
	# 头发：挑染 / 亮色（用户要求"每款发型都有亮色版"）。
	# highlight.style ∈ none / streak / tips / two_tone / whole
	var hl := hair_highlight_for(avatar)
	var hair_hi: Color = hl["color"]
	if str(hl["style"]) == "whole":
		# 整头高亮：直接把发色换成高亮色（仍是同一款发型）
		hair = boost_saturation(hair_hi, 1.15, 1.10)

	# ── 躯干：14 层截面，堆出胸腰臀 ──
	# ── 躯干：三段锥体（髋段 / 腰胸段 / 肩带段）──
	# 之前是 12 片等分横向薄片，正视图能看出一圈圈台阶（"叠盘子"）。
	# 改为三段，每段内部按 1.4cm 细分的线性插值切片，台阶降到 1 个格以内；
	# 段与段之间用腰带/胸线做"构造分界"，让分段看起来是设计而不是误差。
	var torso_segments := [
		{"y0": Y_HIP, "y1": Y_WAIST, "joint": "hips", "trim": trouser.darkened(0.10)},
		{"y0": Y_WAIST, "y1": Y_CHEST + 0.055, "joint": "spine", "trim": cloth.darkened(0.12)},
		{"y0": Y_CHEST + 0.055, "y1": SHOULDER_TOP, "joint": "chest", "trim": cloth.lightened(0.10)},
	]
	var slice_h := 0.011
	for seg in torso_segments:
		var sd: Dictionary = seg
		var seg_y0: float = float(sd.y0)
		var seg_y1: float = float(sd.y1)
		var seg_joint := str(sd.joint)
		var seg_trim: Color = sd.trim
		var n := maxi(3, int(ceil((seg_y1 - seg_y0) / slice_h)))
		var sh := (seg_y1 - seg_y0) / float(n)
		for i in range(n):
			var ym: float = seg_y0 + sh * (float(i) + 0.5)
			var hw := _lerp_torso(ym)
			var w: float = float(hw[0]) * build
			var d: float = float(hw[1]) * build
			if ym < Y_WAIST:
				w *= hip_m
				d *= hip_m
			# 腰部：以 Y_WAIST 为中心收/放，离腰线越近影响越大（女窄腰、男直腰）
			var waist_t := clampf(1.0 - absf(ym - Y_WAIST) / 0.13, 0.0, 1.0)
			if waist_t > 0.0:
				var wf := lerpf(1.0, float(params.get("waist", 1.0)), waist_t)
				w *= wf
				d *= wf
			if ym > Y_CHEST:
				w *= 1.0 + (shoulder_m - 1.0) * 0.5 * (ym - Y_CHEST) / maxf(Y_SHOULDER - Y_CHEST, 0.001)
			# 段首/段尾各留一圈"构造边"（腰带、胸线），让分段可读
			var col: Color = cloth if ym > Y_WAIST - 0.02 else trouser
			if i == 0 or i == n - 1:
				col = seg_trim
			# 姿态：脊柱前倾（驼背/佝偻）——躯干越往上越向前偏，形成弓背
			var lean_z := spine_lean * (ym - Y_HIP) / maxf(SHOULDER_TOP - Y_HIP, 0.01)
			# 不对称：一侧肩低，躯干整体轻微侧偏（固定朝 -x，保证确定性）
			var asym_x := asym * (ym - Y_HIP) / maxf(SHOULDER_TOP - Y_HIP, 0.01)
			# ── 体块膨胀：前/后各算一份，用高斯隆起叠在截面上 ──
			# 胸部前凸、腹部前凸、臀部后凸、肩胛后凸、背沟内收。
			# 不是"贴一块"，而是直接改这一层截面的前后深度与中心，所以侧面轮廓连续。
			var front := float(vol.get("bust", 0.0)) * _bulge(ym, Y_CHEST - 0.012, 0.052) \
				+ float(vol.get("abdomen", 0.0)) * _bulge(ym, Y_WAIST - 0.010, 0.048)
			var back := float(vol.get("buttock", 0.0)) * _bulge(ym, Y_HIP + 0.030, 0.062) \
				+ float(vol.get("scapula", 0.0)) * _bulge(ym, Y_CHEST + 0.040, 0.050)
			# 背沟：只在中段收，越靠髋/肩越浅
			var groove := float(vol.get("back_groove", 0.0)) \
				* _bulge(ym, (Y_CHEST + Y_WAIST) * 0.5, 0.075)
			var depth_total: float = d * 2.0 + front + back - groove
			var z_shift: float = lean_z + (front - back) * 0.5
			parts.append({"bone": seg_joint,
				"center": Vector3(-asym_x * 0.5, ym, z_shift),
				"size": Vector3(w * 2.0, sh * 1.55, depth_total),
				"color": col, "slot": "torso"})
	# ── 垂直方向的凹凸结构（用户点名的：锁骨窝 / 肋弓 / 肩胛 / 背沟 / 三角肌分离 / 膝窝）──
	# 锁骨窝：颈根前方两侧各一个浅凹，用比肤色暗的薄块表现"下陷"
	for sd in [-1.0, 1.0]:
		parts.append({"bone": "chest",
			"center": Vector3(float(sd) * 0.052, SHOULDER_TOP - 0.030, 0.086),
			"size": Vector3(0.052, 0.024, 0.020),
			"color": skin.darkened(0.14), "slot": "clavicle"})
	# 肋弓：胸下一道横向阶差（左右各一段，中间断开，像肋骨转向前腹）
	for sd in [-1.0, 1.0]:
		parts.append({"bone": "spine",
			"center": Vector3(float(sd) * 0.070, Y_CHEST - 0.078, 0.100),
			"size": Vector3(0.086, 0.016, 0.014),
			"color": skin.darkened(0.06), "slot": "rib_arch"})
	# 肩胛骨：背部两侧各一块凸起
	for sd in [-1.0, 1.0]:
		parts.append({"bone": "chest",
			"center": Vector3(float(sd) * 0.058, Y_CHEST + 0.026, -0.104),
			"size": Vector3(0.076, 0.096, 0.022),
			"color": cloth.darkened(0.06), "slot": "scapula"})
	# 背沟：脊柱一线内收（一条比布料略暗的窄带，读起来是沟而不是凸）
	parts.append({"bone": "spine",
		"center": Vector3(0.0, (Y_CHEST + Y_WAIST) * 0.5, -0.112),
		"size": Vector3(0.030, (Y_CHEST - Y_WAIST) * 0.92, 0.012),
		"color": cloth.darkened(0.16), "slot": "back_groove"})

	# 腰带 / 胸线：三段之间的分界构件
	parts.append({"bone": "spine", "center": Vector3(0.0, Y_WAIST, 0.0),
		"size": Vector3(0.310 * build, 0.040, 0.226 * build),
		"color": PALETTE_METAL.darkened(0.35), "slot": "torso_band"})
	parts.append({"bone": "chest", "center": Vector3(0.0, Y_CHEST + 0.055, 0.0),
		"size": Vector3(0.330 * build, 0.026, 0.240 * build),
		"color": trim, "slot": "torso_band"})

	# ── 前后厚度差：躯干不能是等厚的纸板 ──
	# 前侧：胸板与腹部各一块，向前凸出；后侧：两块肩胛隆起。只改 z，不动宽度。
	var chest_half_w: float = CHEST_HALF * build * shoulder_m
	var chest_d: float = CHEST_DEPTH * build
	for zz in [0.0]:
		parts.append({"bone": "chest",
			"center": Vector3(0.0, Y_CHEST + 0.020, chest_d * 0.98),
			"size": Vector3(chest_half_w * 1.62, 0.150, 0.040),
			"color": cloth, "slot": "pectoral"})
		parts.append({"bone": "spine",
			"center": Vector3(0.0, Y_WAIST + 0.040, chest_d * 0.92),
			"size": Vector3(chest_half_w * 1.30, 0.140, 0.028),
			"color": cloth.darkened(0.03), "slot": "abdomen"})
		for sd in [-1.0, 1.0]:
			parts.append({"bone": "chest",
				"center": Vector3(float(sd) * chest_half_w * 0.52, Y_SHOULDER - 0.105, -chest_d * 0.86),
				"size": Vector3(chest_half_w * 0.56, 0.170, 0.030),
				"color": cloth.darkened(0.06), "slot": "scapula"})


	# 臀部：两块向后的凸起，这是"有凹凸关系"最直观的一处
	for side in [-1.0, 1.0]:
		parts.append({"bone": "hips",
			"center": Vector3(float(side) * HIP_X * 0.86, Y_HIP - 0.035, -0.052 * build),
			"size": Vector3(0.115 * build, 0.115, 0.085 * build),
			"color": trouser, "slot": "glute"})

	# 三角肌：肩头两个圆角，形成真实肩宽（躯干不再硬撑到肩宽）。
	# 顶面必须明显低于下巴：肩线过高会"扛在头上"，看起来像没有脖子。
	for side in [-1.0, 1.0]:
		parts.append({"bone": "chest",
			"center": Vector3(float(side) * ARMPIT_HALF * shoulder_m * sqrt(build),
				SHOULDER_TOP - 0.047, 0.0),
			"size": Vector3(0.098 * shoulder_m, 0.094, 0.108),
			"color": cloth, "slot": "deltoid"})
	# 斜方肌：从颈根斜向肩头的楔块，把"脖子—肩"接起来（避免直角肩）。
	# 顶面压在肩线以下 2mm，不再形成第二个凸起。
	for side in [-1.0, 1.0]:
		parts.append({"bone": "chest",
			"center": Vector3(float(side) * (ARMPIT_HALF * 0.52) * shoulder_m,
				SHOULDER_TOP - 0.036, -0.004),
			"size": Vector3(ARMPIT_HALF * 0.62 * shoulder_m, 0.068, 0.100),
			"color": cloth.darkened(0.04), "slot": "trapezius"})

	# ── 颈 ──
	parts.append({"bone": "neck", "center": Vector3(0.0, Y_NECK + 0.012, 0.006),
		"size": Vector3(0.098, 0.062, 0.094), "color": skin, "slot": "neck"})
	# 颈根：把"胸顶 → 颈底"这段填满。否则肩带(≈1.41)与颈(≈1.47)之间空出 5cm，
	# 渲染出来就是"头浮在身体上方"（结构性缺口，不是错觉）。
	parts.append({"bone": "neck", "center": Vector3(0.0, Y_NECK - 0.030, 0.004),
		"size": Vector3(0.130, 0.090, 0.116), "color": skin.darkened(0.04), "slot": "neck_base"})
	# 肩轭：从躯干顶横跨到手臂内侧，保证"躯干—三角肌—上臂"三者有重叠
	for sd in [-1.0, 1.0]:
		parts.append({"bone": "chest",
			"center": Vector3(float(sd) * ARMPIT_HALF * 0.62 * shoulder_m, SHOULDER_TOP - 0.030, 0.0),
			"size": Vector3(ARMPIT_HALF * 1.05 * shoulder_m, 0.070, 0.150),
			"color": cloth, "slot": "shoulder_yoke"})
	# ── 斜方肌斜坡：肩 → 颈的过渡 ──
	# 实测躯干半宽 0.199 直接跳到颈根 0.065，中间空无一物，
	# 正面/背面都读成"头浮在细杆上"。这里补 4 段递减，形成连续斜坡。
	var trap_halfs := [0.190, 0.150, 0.110, 0.074]
	var ramp_h: float = (Y_HEAD_BOTTOM - SHOULDER_TOP) * 0.62
	var seg_h: float = ramp_h / float(trap_halfs.size())
	for i in range(trap_halfs.size()):
		var hy: float = SHOULDER_TOP + seg_h * (float(i) + 0.5)
		var halfw: float = float(trap_halfs[i]) * shoulder_m
		parts.append({"bone": "chest",
			"center": Vector3(0.0, hy, -0.004),
			"size": Vector3(halfw * 2.0, seg_h * 1.35, 0.140 - float(i) * 0.012),
			"color": cloth if i < 2 else skin,
			"slot": "trap_ramp"})

	# ── 头：颅骨 + 脸型轮廓 + 下颌 + 后脑 ──
	# 脸型由 avatar 的 culture 权重决定（见 face_shape_for），影响额宽、颧宽、
	# 颌宽、下巴长度——同一人种内部也有差异，但分布不同。
	var fs := face_shape_for(avatar)
	var fsp: Dictionary = fs["params"]
	var head_w: float = 0.176 * float(fsp.get("forehead_w", 1.0))
	var cheek_mul: float = float(fsp.get("cheek_w", 1.0))
	var jaw_mul: float = float(fsp.get("jaw_w", 1.0))
	var chin_mul: float = float(fsp.get("chin_w", 1.0))
	var chin_len: float = float(fsp.get("chin_len", 1.0))
	# 脸部精修（女性权重强、男性弱，但同样生效——用户明确要求两边都可用）
	var face_ref := face_refine_for(sex)
	var lower_taper := float(face_ref.lower_taper)   # 下半脸收窄（<1 收，>1 放）
	var face_mass := float(face_ref.mass)
	var head_cy: float = (Y_HEAD_BOTTOM + Y_HEAD_TOP) * 0.5
	var head_h: float = Y_HEAD_TOP - Y_HEAD_BOTTOM
	# 含胸/驼背时头整体前移（不是低头，是颈根前伸）
	var hfw := float(arch_p.get("head_fwd", 0.0))
	# **颅骨改成 10 层横向薄片**：每层有自己的宽/深/前后偏移，
	# 从下颌到颅顶逐步收放，体素化后轮廓是阶梯式的"圆"，不再是纯方块。
	# 层表的 t 从 0（下巴底）到 1（颅顶）。
	var head_layers := [
		# t     宽乘   深乘   前移
		[0.00, 0.62, 0.74, 0.012],  # 下颌底
		[0.11, 0.74, 0.84, 0.010],  # 下颌
		[0.22, 0.84, 0.92, 0.008],  # 颌线
		[0.33, 0.92, 0.97, 0.006],  # 颊下
		[0.44, 0.98, 1.00, 0.004],  # 颊（最宽）
		[0.55, 1.00, 1.00, 0.002],  # 眼线
		[0.66, 0.99, 0.99, 0.000],  # 眉线
		[0.77, 0.97, 0.97, -0.002],  # 额下
		[0.88, 0.92, 0.94, -0.004],  # 额中
		[1.00, 0.80, 0.86, -0.006],  # 颅顶
	]
	var layer_n := head_layers.size()
	for li in range(layer_n):
		var L: Array = head_layers[li]
		var t: float = float(L[0])
		# 只保留颅骨上半：下半脸改由斜向方条构成（见下）
		if t < 0.66:
			continue
		var wmul: float = float(L[1])
		var dmul: float = float(L[2])
		var width_mul := wmul * float(fsp.get("forehead_w", 1.0))
		if t > 0.88:
			width_mul *= lerpf(1.0, 0.93, (t - 0.88) / 0.12)
		width_mul *= face_mass
		var ly: float = Y_HEAD_BOTTOM + head_h * t
		var lh: float = head_h / float(layer_n) * 1.18
		parts.append({"bone": "head",
			"center": Vector3(0.0, ly, 0.004 + float(L[3])),
			"size": Vector3(head_w * width_mul, lh, 0.190 * dmul),
			"color": skin, "slot": "head"})

	# ── 脸型：**8 块斜向方条**（两侧各 4 块）逼近弧线 ──
	# 这是用户明确的约束：两侧脸合计只允许 8 个曲线长方块，且必须斜放。
	# 每块绕 Z 轴旋转，沿颧骨→下颌逐渐加大倾角，叠出连续的弧面轮廓。
	var core_w: float = head_w * 0.74 * face_mass
	parts.append({"bone": "head",
		"center": Vector3(0.0, Y_HEAD_BOTTOM + 0.104, 0.006),
		"size": Vector3(core_w, head_h * 0.62, 0.176),
		"color": skin, "slot": "head"})
	# [高度, |x|, 倾角, 长, 厚]
	# 长而薄、重叠量大，才不会在轮廓上露出锯齿
	var curve_bars := [
		[0.1660, 0.0644, 7.0, 0.112, 0.018],
		[0.1260, 0.0448, 18.0, 0.110, 0.018],
		[0.0860, 0.0322, 32.0, 0.080, 0.017],
		[0.0480, 0.0230, 48.0, 0.062, 0.016],
	]
	for sd in [-1.0, 1.0]:
		for ci in range(4):
			var cb: Array = curve_bars[ci]
			parts.append({"bone": "head",
				"center": Vector3(float(sd) * float(cb[1]) * face_mass,
					Y_HEAD_BOTTOM + float(cb[0]) * chin_len, 0.010),
				"size": Vector3(float(cb[4]) * face_mass, float(cb[3]), 0.168),
				"color": skin.darkened(0.012 * float(ci)),
				"slot": "face_curve",
				"rot": Vector3(0.0, 0.0, -float(sd) * float(cb[2]))})
	# 下巴：两块收放（结构件，不计入脸型曲线块）
	for jl in [[0.14, 0.056], [0.54, 0.072]]:
		var j: Array = jl
		parts.append({"bone": "head",
			"center": Vector3(0.0,
				Y_HEAD_BOTTOM + 0.050 * chin_len * float(j[0]), 0.020),
			"size": Vector3(float(j[1]) * chin_mul * face_mass,
				0.050 * chin_len * 0.58, 0.132 * face_mass),
			"color": skin.darkened(0.02), "slot": "jaw"})
	# 颧骨：宽窄与高度随脸型（菱形/高颧骨更突）
	var cheek_y: float = Y_HEAD_BOTTOM + (0.112 if float(fsp.get("cheek_y", 0.0)) <= 0.0 else 0.124)
	for sd in [-1.0, 1.0]:
		parts.append({"bone": "head",
			"center": Vector3(float(sd) * 0.058 * cheek_mul, cheek_y, 0.086),
			"size": Vector3(0.038 * cheek_mul, 0.040, 0.032),
			"color": skin.lightened(0.03), "slot": "cheek"})
	# 下颌线：方脸/厚下巴更平（横向一块），尖颌则收成楔形
	if float(fsp.get("flat", 0.0)) > 0.0 or float(fsp.get("chin_deep", 0.0)) > 0.0:
		parts.append({"bone": "head",
			"center": Vector3(0.0, Y_HEAD_BOTTOM + 0.020, 0.052),
			"size": Vector3(0.150 * jaw_mul, 0.034, 0.140),
			"color": skin.darkened(0.03), "slot": "jawline"})
	# 后脑：向后鼓一点
	parts.append({"bone": "head", "center": Vector3(0.0, Y_HEAD_BOTTOM + 0.098, -0.096),
		"size": Vector3(0.170, 0.140, 0.070), "color": skin, "slot": "occiput"})
	_build_face(parts, avatar, skin, head_cy, fs, hair)
	# 耳：略微贴近颅侧；女性整体小 12%，不再像向外突出的把手。
	var ear_scale := 0.88 if sex == "female" else 1.0
	for side in [-1.0, 1.0]:
		parts.append({"bone": "head",
			"center": Vector3(float(side) * 0.086, Y_HEAD_BOTTOM + 0.118, -0.002),
			"size": Vector3(0.017 * ear_scale, 0.050 * ear_scale, 0.034 * ear_scale),
			"color": skin.darkened(0.06), "slot": "ear"})

# ── 腿：11 层半径轮廓，膝收、小腿鼓、踝细 ──
	for side in [-1.0, 1.0]:
		var hx: float = float(side) * HIP_X
		var seg_steps := 11
		for i in range(seg_steps):
			var ya: float = Y_ANKLE + (Y_HIP - Y_ANKLE) * float(seg_steps - i - 1) / float(seg_steps)
			var yb: float = Y_ANKLE + (Y_HIP - Y_ANKLE) * float(seg_steps - i) / float(seg_steps)
			var ym: float = (ya + yb) * 0.5
			var r: float = _lerp_profile(LEG_PROFILE, ym) * limb_m * 1.22
			var bone: String = ("thigh_" if ym > Y_KNEE else "shin_") + ("l" if side < 0.0 else "r")
			parts.append({"bone": bone,
				"center": Vector3(hx, ym, 0.0),
				"size": Vector3(r * 2.0, (yb - ya) * 1.04, r * 2.06),
				"color": trouser if ym > 0.16 else skin, "slot": "leg"})

		# 脚：脚掌 + 脚趾节（不是一块方块）
		var foot_bone: String = "foot_" + ("l" if side < 0.0 else "r")
		parts.append({"bone": foot_bone, "center": Vector3(hx, 0.045, 0.052),
			"size": Vector3(0.098, 0.070, 0.230), "color": shoe, "slot": "foot"})
		parts.append({"bone": foot_bone, "center": Vector3(hx, 0.030, 0.158),
			"size": Vector3(0.090, 0.048, 0.070), "color": shoe.lightened(0.06), "slot": "toe"})

	# ── 臂：10 层轮廓，三角肌→肘→腕。臂中心放在肩端点下方，
	#    与三角肌部分重叠，才不会出现"手臂浮在身体里"的断层。
	# 袖子：按 sleeve_len 生成独立袖筒（半径 = 臂半径 × loose + 厚度），
	# 袖口加一圈让长短可读；袖筒以下是裸露手臂。
	var cloth_cfg: Dictionary = avatar.get("clothing", {}) \
		if avatar.get("clothing", null) is Dictionary else {}
	var sleeve_len := str(cloth_cfg.get("sleeve_len", ""))
	if sleeve_len == "":
		sleeve_len = "long" if sleeves else "none"
	var loose := clampf(float(cloth_cfg.get("loose", 1.0)), 0.95, 1.45)
	var sleeve_bottom := SHOULDER_TOP + 1.0
	match sleeve_len:
		"cap":
			sleeve_bottom = SHOULDER_TOP - 0.062
		"short":
			sleeve_bottom = SHOULDER_TOP - 0.132
		"elbow":
			sleeve_bottom = ELBOW_Y + 0.012
		"long":
			sleeve_bottom = WRIST_Y + 0.012
		_:
			sleeve_bottom = SHOULDER_TOP + 1.0
	for side in [-1.0, 1.0]:
		var sx: float = float(side) * ARMPIT_HALF * shoulder_m * sqrt(build)
		var seg_steps := 10
		for i in range(seg_steps):
			var ya: float = WRIST_Y + (SHOULDER_TOP - WRIST_Y) * float(seg_steps - i - 1) / float(seg_steps)
			var yb: float = WRIST_Y + (SHOULDER_TOP - WRIST_Y) * float(seg_steps - i) / float(seg_steps)
			var ym: float = (ya + yb) * 0.5
			var r_arm: float = _lerp_profile(ARM_PROFILE, ym) * limb_m * 1.04
			var bone: String = ("upperarm_" if ym > ELBOW_Y else "forearm_") + ("l" if side < 0.0 else "r")
			var in_sleeve: bool = ym <= SHOULDER_TOP + 0.001 and ym >= sleeve_bottom
			var r: float = r_arm
			var col: Color = skin
			var sl: String = "arm"
			if in_sleeve:
				# 布料有松量：袖筒比手臂粗，且随 loose 变化
				r = _sleeve_r(ym, r_arm, loose, sleeve_bottom)
				col = cloth
				sl = "sleeve"
			parts.append({"bone": bone,
				"center": Vector3(sx, ym, 0.0),
				"size": Vector3(r * 2.0, (yb - ya) * 1.04, r * 2.0),
				"color": col, "slot": sl})
		# 肩头：袖山盖住三角肌，避免肩膀是裸的直角
		if sleeve_len != "none":
			var r_sh: float = _lerp_profile(ARM_PROFILE, SHOULDER_TOP - 0.010) \
				* limb_m * 1.04 * loose + 0.020 * loose
			parts.append({"bone": "chest",
				"center": Vector3(sx, SHOULDER_TOP - 0.020, 0.0),
				"size": Vector3(r_sh * 2.0, 0.056, r_sh * 2.0),
				"color": cloth, "slot": "sleeve_cap"})
		# 肘部球接：弯肘时袖筒上下两段会分开一个楔形缝，
		# 这里在关节处补一颗球（挂在上臂骨上，留在转轴上）
		if sleeve_len != "none" and sleeve_bottom < ELBOW_Y - 0.005:
			var re: float = _lerp_profile(ARM_PROFILE, ELBOW_Y) * limb_m * 1.04 \
				* loose + 0.023 * loose
			parts.append({"bone": "upperarm_" + ("l" if side < 0.0 else "r"),
				"center": Vector3(sx, ELBOW_Y, 0.0),
				"size": Vector3(re * 1.98, re * 1.52, re * 1.98),
				"color": cloth, "slot": "elbow"})
		# 袖口：袖筒下端一圈，读得出袖长
		if sleeve_len != "none":
			var rc: float = _lerp_profile(ARM_PROFILE, sleeve_bottom) * limb_m * 1.04 \
				* loose + 0.011 * loose
			var cb: String = ("upperarm_" if sleeve_bottom > ELBOW_Y else "forearm_") \
				+ ("l" if side < 0.0 else "r")
			parts.append({"bone": cb,
				"center": Vector3(sx, sleeve_bottom + 0.014, 0.0),
				"size": Vector3(rc * 2.0, 0.028, rc * 2.0),
				"color": trim, "slot": "cuff"})


		# 手：掌 + 四指并拢的一块 + 拇指
		var hand_bone: String = "hand_" + ("l" if side < 0.0 else "r")
		parts.append({"bone": hand_bone, "center": Vector3(sx, WRIST_Y - 0.042, 0.004),
			"size": Vector3(0.078, 0.070, 0.052), "color": skin, "slot": "palm"})
		parts.append({"bone": hand_bone, "center": Vector3(sx, WRIST_Y - 0.098, 0.010),
			"size": Vector3(0.072, 0.068, 0.044), "color": skin.darkened(0.04), "slot": "fingers"})
		parts.append({"bone": hand_bone, "center": Vector3(sx - float(side) * 0.048, WRIST_Y - 0.062, 0.026),
			"size": Vector3(0.030, 0.056, 0.034), "color": skin.darkened(0.02), "slot": "thumb"})



	# ── 衣物廓形：不同服装给出不同的"剪影"，而不只是换颜色 ──
	# 数据驱动的裁缝库优先：选定的 11 套服装都在 avatar_wardrobe.CLOTH 里定义
	var hem_done := false
	var wardrobe_boxes: Array = WARDROBE.cloth_boxes(cloth_id)
	if not wardrobe_boxes.is_empty():
		var tokens2 := {
			"cloth": cloth, "cloth_dark": cloth.darkened(0.16), "cloth_light": cloth.lightened(0.18),
			"trim": trim, "metal": PALETTE_METAL, "pants": trouser, "shoe": shoe,
		}
		# 服装原始尺寸（28–40cm 宽）远大于躯干（约 21cm），渲染出来就是
		# 一块贴在胸前的独立方盒。按躯干宽度收敛，让衣服真正包住身体。
		var torso_w: float = 0.214 * build * shoulder_m
		var max_garment_w: float = torso_w * 1.10
		var garment_bottom := SHOULDER_TOP
		var garment_half := 0.0
		for b in wardrobe_boxes:
			var e2: Array = b
			# 第 8 项是骨骼名（裙子/下摆挂 hips，跟着髋摆；默认 chest）
			var kb := str(e2[7]) if e2.size() > 7 else "chest"
			var gw: float = float(e2[3])
			if gw > max_garment_w:
				gw = max_garment_w
			parts.append({"bone": kb,
				"center": Vector3(float(e2[0]) * 0.78,
					SHOULDER_TOP + float(e2[1]), float(e2[2]) * 0.94),
				"size": Vector3(gw, float(e2[4]), float(e2[5]) * 0.94),
				"color": tokens2.get(str(e2[6]), cloth), "slot": "outfit",
				"garment": cloth_id})
			garment_bottom = minf(garment_bottom,
				SHOULDER_TOP + float(e2[1]) - float(e2[4]) * 0.5)
			garment_half = maxf(garment_half, gw * 0.5)
		# 布料垂落：下摆做成 6 片垂布（长短不一），而不是一圈环
		if loose > 1.05 and garment_bottom < SHOULDER_TOP - 0.05:
			hem_done = true
			var hip_hw4: Array = _lerp_torso(Y_HIP)
			var base_half: float = maxf(float(hip_hw4[0]) * build * hip_m,
				maxf(garment_half, 0.10))
			var rad: float = base_half * loose * 0.92
			var depth_rad: float = 0.112 * loose
			# 两排垂布：外层 6 片 + 内层 6 片（错开 30°），互相遮挡堆叠
			for row in range(2):
				var panel_n: int = 6
				var row_rad: float = rad * (1.0 - float(row) * 0.16)
				var row_depth: float = depth_rad * (1.0 - float(row) * 0.14)
				var row_top: float = garment_bottom - float(row) * 0.034
				for pi in range(panel_n):
					var ang: float = TAU * (float(pi) + float(row) * 0.5) / float(panel_n)
					var ph: float = (0.056 - float(row) * 0.010) \
						+ float((pi * 7 + row * 3) % 5) * 0.009
					parts.append({"bone": "hem",
						"center": Vector3(sin(ang) * row_rad,
							row_top - ph * 0.5,
							cos(ang) * row_depth + 0.006),
						"size": Vector3(row_rad * 0.80, ph, row_depth * 1.12),
						"color": cloth.darkened(0.04 + float((pi + row) % 2) * 0.05),
						"slot": "hem",
						"rot": Vector3(float(pi % 3 - 1) * 2.5, 0.0,
							float(pi % 2 - 0.5) * 5.0)})
		# 领子：完整环绕脖子（后片 + 左右侧片 + 前片），按服装样式选领型。
		# 之前只有正面一块贴片，侧面和背后是空的——这是"领子不成立"的直接原因。
		var cboxes: Array = collar_boxes(cloth_id)
		for cb in cboxes:
			var ce: Array = cb
			parts.append({"bone": "neck",
				"center": Vector3(float(ce[0]), Y_NECK + float(ce[1]), float(ce[2])),
				"size": Vector3(float(ce[3]), float(ce[4]), float(ce[5])),
				"color": tokens2.get(str(ce[6]), cloth), "slot": "collar"})
	# 兜底：旧路径（非裁缝库）没有 garment_bottom，也要有下摆垂落
	if loose > 1.05 and not hem_done:
		var hip_hw2: Array = _lerp_torso(Y_HIP)
		var hip_half2: float = float(hip_hw2[0]) * build * hip_m
		var rad2: float = hip_half2 * loose * 0.92
		var depth2: float = 0.112 * loose
		for row2 in range(2):
			var row_rad2: float = rad2 * (1.0 - float(row2) * 0.16)
			var row_depth2: float = depth2 * (1.0 - float(row2) * 0.14)
			var row_top2: float = Y_HIP - 0.150 - float(row2) * 0.034
			for pi2 in range(6):
				var ang2: float = TAU * (float(pi2) + float(row2) * 0.5) / 6.0
				var ph2: float = (0.056 - float(row2) * 0.010) \
					+ float((pi2 * 5 + row2 * 3) % 5) * 0.009
				parts.append({"bone": "hem",
					"center": Vector3(sin(ang2) * row_rad2, row_top2 - ph2 * 0.5,
						cos(ang2) * row_depth2 + 0.006),
					"size": Vector3(row_rad2 * 0.80, ph2, row_depth2 * 1.12),
					"color": cloth.darkened(0.04 + float((pi2 + row2) % 2) * 0.05),
					"slot": "hem",
					"rot": Vector3(float(pi2 % 3 - 1) * 2.5, 0.0,
						float(pi2 % 2 - 0.5) * 5.0)})

	var collar_y := Y_SHOULDER - 0.02
	if wardrobe_boxes.is_empty():
		match cloth_id:
			"cloth_jacket":
				# 翻领：胸前两块向外撇的斜片 + 下摆
				for side in [-1.0, 1.0]:
					parts.append({"bone": "chest",
						"center": Vector3(float(side) * 0.070, collar_y - 0.10, 0.100),
						"size": Vector3(0.086, 0.190, 0.030), "color": cloth.darkened(0.10), "slot": "lapel"})
				parts.append({"bone": "spine", "center": Vector3(0.0, Y_WAIST - 0.055, 0.0),
					"size": Vector3(0.360 * shoulder_m, 0.110, 0.250 * build), "color": cloth.darkened(0.05), "slot": "hem"})
			"cloth_coat_long":
				# 长大衣：下摆到大腿中段（原来那块 0.64m 大盒子会像箱子罩住腿）
				parts.append({"bone": "hips", "center": Vector3(0.0, Y_HIP - 0.185, -0.006),
					"size": Vector3(0.300 * hip_m, 0.420, 0.200 * build), "color": cloth.darkened(0.04), "slot": "coat"})
				parts.append({"bone": "chest", "center": Vector3(0.0, collar_y + 0.004, -0.008),
					"size": Vector3(0.250, 0.080, 0.180), "color": cloth.darkened(0.12), "slot": "collar"})
			"cloth_apron":
				# 围裙：胸兜 + 腰带 + 前片
				parts.append({"bone": "spine", "center": Vector3(0.0, Y_WAIST + 0.055, 0.118),
					"size": Vector3(0.230, 0.300, 0.016), "color": cloth.lightened(0.08), "slot": "apron_bib"})
				parts.append({"bone": "hips", "center": Vector3(0.0, Y_WAIST + 0.004, 0.0),
					"size": Vector3(0.340, 0.030, 0.260), "color": cloth.darkened(0.30), "slot": "apron_tie"})
				parts.append({"bone": "hips", "center": Vector3(0.0, Y_HIP - 0.160, 0.112),
					"size": Vector3(0.300, 0.400, 0.016), "color": cloth.lightened(0.05), "slot": "apron_skirt"})
			"cloth_layered":
				# 叠穿：领口第二层 + 下摆露边
				parts.append({"bone": "chest", "center": Vector3(0.0, collar_y - 0.045, 0.020),
					"size": Vector3(0.270, 0.110, 0.250), "color": cloth.darkened(0.16), "slot": "inner_layer"})
				parts.append({"bone": "hips", "center": Vector3(0.0, Y_WAIST - 0.090, 0.0),
					"size": Vector3(0.320, 0.060, 0.240), "color": cloth.lightened(0.14), "slot": "hem"})
			"cloth_loose":
				# 宽松：整体外扩一圈
				parts.append({"bone": "spine", "center": Vector3(0.0, (Y_WAIST + Y_CHEST) * 0.5, 0.0),
					"size": Vector3(0.395 * shoulder_m, 0.560, 0.290 * build), "color": cloth, "slot": "oversized"})
			"cloth_tunic":
				# 束腰长衫：下摆过胯 + 腰带 + 立领
				parts.append({"bone": "hips", "center": Vector3(0.0, Y_HIP - 0.115, 0.0),
					"size": Vector3(0.330 * hip_m, 0.230, 0.230 * build), "color": cloth.darkened(0.03), "slot": "tunic_hem"})
				parts.append({"bone": "spine", "center": Vector3(0.0, Y_WAIST + 0.006, 0.0),
					"size": Vector3(0.300, 0.036, 0.226), "color": cloth.darkened(0.30), "slot": "belt"})
				parts.append({"bone": "chest", "center": Vector3(0.0, collar_y + 0.006, 0.0),
					"size": Vector3(0.196, 0.070, 0.166), "color": trim, "slot": "collar"})
			"cloth_vest":
				# 背心：无袖（手臂露皮肤）+ 前襟两片 + 侧缝
				for sd in [-1.0, 1.0]:
					parts.append({"bone": "chest",
						"center": Vector3(float(sd) * 0.070 * shoulder_m, Y_CHEST + 0.010, 0.116),
						"size": Vector3(0.104 * shoulder_m, 0.300, 0.020), "color": cloth, "slot": "vest_front"})
				parts.append({"bone": "spine", "center": Vector3(0.0, Y_WAIST + 0.020, 0.0),
					"size": Vector3(0.318, 0.030, 0.240), "color": cloth.darkened(0.24), "slot": "belt"})
			"cloth_overalls":
				# 背带裤：胸兜 + 两条肩带 + 侧扣
				parts.append({"bone": "chest", "center": Vector3(0.0, Y_CHEST - 0.020, 0.118),
					"size": Vector3(0.190 * shoulder_m, 0.220, 0.018), "color": cloth.darkened(0.06), "slot": "bib"})
				for sd in [-1.0, 1.0]:
					parts.append({"bone": "chest",
						"center": Vector3(float(sd) * 0.078 * shoulder_m, Y_CHEST + 0.115, 0.104),
						"size": Vector3(0.040, 0.240, 0.020), "color": cloth.darkened(0.14), "slot": "strap"})
					parts.append({"bone": "hips",
						"center": Vector3(float(sd) * 0.150 * hip_m, Y_HIP - 0.090, 0.098),
						"size": Vector3(0.036, 0.036, 0.036), "color": PALETTE_METAL, "slot": "buckle"})
			"cloth_coat_short":
				# 短外套：翻领 + 及胯下摆 + 前襟开口
				for sd in [-1.0, 1.0]:
					parts.append({"bone": "chest",
						"center": Vector3(float(sd) * 0.072 * shoulder_m, collar_y - 0.095, 0.104),
						"size": Vector3(0.088 * shoulder_m, 0.200, 0.030), "color": cloth.darkened(0.12), "slot": "lapel"})
				parts.append({"bone": "hips", "center": Vector3(0.0, Y_HIP - 0.055, 0.0),
					"size": Vector3(0.344 * hip_m, 0.150, 0.244 * build), "color": cloth.darkened(0.05), "slot": "coat_hem"})
			_:
				# 工装连体：胸袋 + 腰带 + 卷袖口
				parts.append({"bone": "chest", "center": Vector3(-0.078 * shoulder_m, Y_CHEST + 0.040, 0.112),
					"size": Vector3(0.100, 0.090, 0.014), "color": cloth.darkened(0.14), "slot": "pocket"})
				parts.append({"bone": "spine", "center": Vector3(0.0, Y_WAIST + 0.010, 0.0),
					"size": Vector3(0.330, 0.034, 0.250), "color": cloth.darkened(0.35), "slot": "belt"})
	# 袖口/裤脚翻边：手臂上衣与皮肤的分界处加一道亮边
	for side in [-1.0, 1.0]:
		parts.append({"bone": "forearm_" + ("l" if side < 0.0 else "r"),
			"center": Vector3(float(side) * ARMPIT_HALF * shoulder_m, 1.075, 0.0),
			"size": Vector3(0.108 * limb_m, 0.038, 0.108 * limb_m),
			"color": trim, "slot": "cuff"})

	# ── 头发：按发型给不同剪影（不只是两块）──
	_add_hair(parts, str(avatar.get("hair", {}).get("id", "")), hair, cloth, trim, hair_hi,
		str(hl["style"]))
	# 驼背/佝偻：头整体前移（连同头发、五官一起移），否则脸会"钻出"发型
	if absf(hfw) > 0.0005:
		for prt in parts:
			var pd: Dictionary = prt
			var pb := str(pd.get("bone", ""))
			if pb == "head":
				var pc: Vector3 = pd.get("center", Vector3.ZERO)
				pd["center"] = pc + Vector3(0.0, 0.0, hfw)
			elif pb == "neck":
				var pc2: Vector3 = pd.get("center", Vector3.ZERO)
				pd["center"] = pc2 + Vector3(0.0, 0.0, hfw * 0.45)

	# ── 身体状况：绷带 / 敷料 ──
	if bool(body.get("injured", false)):
		parts.append({"bone": "chest", "center": Vector3(0.0, 1.230, 0.118),
			"size": Vector3(0.190, 0.075, 0.020), "color": palette.get("gauze", Color(0.86, 0.85, 0.79)), "slot": "bandage"})
	if bool(body.get("sick", false)):
		parts.append({"bone": "forearm_l", "center": Vector3(-(SHOULDER_HALF + 0.004), 1.030, 0.010),
			"size": Vector3(0.070, 0.058, 0.062), "color": palette.get("gauze", Color(0.86, 0.85, 0.79)).darkened(0.06), "slot": "dressing"})

	# ── 疲劳：轻微佝偻（几何层面，动画层还会再叠一层）──
	if fatigue > 0.5:
		var s := (fatigue - 0.5) * 2.0
		parts.append({"bone": "chest", "center": Vector3(0.0, 1.330, -0.030 * s),
			"size": Vector3(0.020, 0.120, 0.220), "color": cloth.darkened(0.10), "slot": "slouch"})

	return _apply_skeleton(parts, params)

## 发型剪影：14 种发型各自给不同的体积分布（顶部/后脑/鬓角/披发/束发）。
## 全部挂在 head 骨上，跟着脖子动。
## 挑染：在现有发型剪影上叠一层亮色块（不改剪影，只改色块分布）
## style: streak=一束 / tips=发梢 / two_tone=左右分区 / whole=已整体换色 / none=无
## ── 挑染/染发是**变体**：只改已存在头发的颜色，不新增任何几何 ──
## 这样"发型样式"与"着色"彻底分离：
##   同款发型在任意颜色/挑染下剪影完全一致（可被探针证明），
##   也彻底消除了旧实现里"挑染飘在头侧/头顶"的 artifact。
## style: none / whole / two_tone / streak / tips
static func _apply_hair_variant(parts: Array, start: int, col: Color, style: String) -> void:
	if style == "none" or start < 0 or start >= parts.size():
		return
	var idxs: Array = []
	for i in range(start, parts.size()):
		var d: Dictionary = parts[i]
		if str(d.get("slot", "")).begins_with("hair"):
			idxs.append(i)
	if idxs.is_empty():
		return
	var chosen: Array = []
	match style:
		"whole":
			chosen = idxs.duplicate()
		"two_tone":
			for i in idxs:
				var c: Vector3 = (parts[i] as Dictionary).get("center", Vector3.ZERO)
				if c.x <= 0.0:
					chosen.append(i)
		"streak":
			# 最靠前的一小块：z 最大、横向最窄优先
			var best := -1
			var best_score := -1.0e9
			for i in idxs:
				var dd: Dictionary = parts[i]
				var c2: Vector3 = dd.get("center", Vector3.ZERO)
				var s2: Vector3 = dd.get("size", Vector3.ZERO)
				var score: float = c2.z * 2.0 - absf(c2.x) * 1.2 + s2.x * 0.4
				if score > best_score:
					best_score = score
					best = i
			if best >= 0:
				chosen = [best]
		"tips":
			# 最低的一批（发梢）
			var min_y := 1.0e9
			for i in idxs:
				var c3: Vector3 = (parts[i] as Dictionary).get("center", Vector3.ZERO)
				min_y = minf(min_y, c3.y)
			for i in idxs:
				var c4: Vector3 = (parts[i] as Dictionary).get("center", Vector3.ZERO)
				if c4.y < min_y + 0.030:
					chosen.append(i)
		_:
			chosen = []
	for i in chosen:
		var dd2: Dictionary = parts[i]
		dd2["color"] = col

## 挑染/亮色：按 avatar 哈希确定性地给（同一角色每次一样）
## 亮色取自高亮度调色板（粉/青/黄/绿/紫/橙），符合"跳脱"的方向。
const HAIR_BRIGHT := [
	Color("e8508c"), Color("39c8d6"), Color("f2d24a"),
	Color("7ad86a"), Color("a678e8"), Color("f2913c"),
]

static func hair_highlight_for(avatar: Dictionary) -> Dictionary:
	var explicit := str(avatar.get("hair_highlight", ""))
	var idk := str(avatar.get("id", "")) + str(avatar.get("hair", {})) \
		+ str(avatar.get("sex", ""))
	var h := absi(idk.hash())
	var bright: Color = HAIR_BRIGHT[h % HAIR_BRIGHT.size()]
	# 显示概率：45% 有挑染；其中 1/5 是整头亮色（"高亮度头发"）
	var roll := (h / 7) % 100
	var style := "none"
	if roll < 9:
		style = "whole"
	elif roll < 27:
		style = "streak"
	elif roll < 38:
		style = "tips"
	elif roll < 45:
		style = "two_tone"
	if explicit != "":
		style = explicit
	return {"style": style, "color": bright}


## 头发分类：秃 / 头帽 / 短发（短发外壳更薄）
const HAIR_BALD := ["hair_shaved", "hair_shaved_scar", "hair_none", ""]
const HAIR_HEADWEAR := ["hair_hood", "hair_headscarf", "hair_kerchief"]
const HAIR_SHORT := ["hair_buzz", "hair_buzz_grey", "hair_crew_fade",
	"hair_undercut_pompadour"]

## 所有非秃发型共享的"颅顶外壳"。
## 旧实现每款发型只有一顶薄帽 → 额头、鬓角、后脑全露，看起来像谢顶。
## 外壳保证头发真正包住头：顶盖 + 两侧鬓角 + 后脑 + 前发际线。
## short_style=true 时整体更薄（寸头/渐层）。
## 返回 [dx, dy, dz, sx, sy, sz, token]，dy 相对 Y_HEAD_BOTTOM。
static func _hair_shell(short_style: bool) -> Array:
	var t: float = 0.60 if short_style else 1.0
	return [
		# 顶盖：覆盖整个颅顶，略宽于颅骨形成发量
		[0.0, 0.219, -0.002, 0.196, 0.050 * t + 0.016, 0.208, "hair"],
		# 后脑：从颅顶一直盖到颈窝
		[0.0, 0.140, -0.100, 0.188, 0.176 * t + 0.022, 0.054, "hair"],
		# 左右鬓角：盖住颞部，只留耳朵露出
		[-0.092, 0.158, -0.012, 0.024, 0.150 * t + 0.022, 0.172, "hair_dark"],
		[0.092, 0.158, -0.012, 0.024, 0.150 * t + 0.022, 0.172, "hair_dark"],
		# 前发际线：压低额头，但保留眉毛与眉上一小条
		[0.0, 0.203, 0.097, 0.182, 0.030 * t + 0.012, 0.032, "hair"],
	]

static func _add_hair(parts: Array, hair_id: String, hair: Color,
		cloth: Color = Color(0.3, 0.34, 0.3), trim: Color = Color(0.5, 0.55, 0.5),
		hair_hi: Color = Color(0.9, 0.4, 0.6), hi_style: String = "none") -> void:
	var start := parts.size()
	if hair_id == "" or hair_id == "hair_none":
		return
	var tokens := {
		"hair": hair, "hair_dark": hair.darkened(0.16), "hair_light": hair.lightened(0.22),
		"cloth": cloth, "cloth_dark": cloth.darkened(0.14), "cloth_light": cloth.lightened(0.16),
		"trim": trim, "skin": Color("c8a288"),
	}
	# ① 新生成器：**前发 / 中发 / 后发三段独立**，支持分缝、倾斜发束、
	#    发梢不规则、后脑分层与四档长度各自的轮廓参数。
	var built: Array = HAIRGEN.build(hair_id)
	if not built.is_empty():
		for b in built:
			var d2: Dictionary = b
			var prt: Dictionary = {"bone": "head",
				"center": Vector3(float(d2.get("dx", 0.0)),
					Y_HEAD_BOTTOM + float(d2.get("dy", 0.0)), float(d2.get("dz", 0.0))),
				"size": Vector3(maxf(0.006, float(d2.get("sx", 0.02))),
					maxf(0.006, float(d2.get("sy", 0.02))),
					maxf(0.006, float(d2.get("sz", 0.02)))),
				"color": tokens.get(str(d2.get("token", "hair")), hair), "slot": "hair"}
			var rt: Vector3 = d2.get("rot", Vector3.ZERO)
			if rt != Vector3.ZERO:
				prt["rot"] = rt
			parts.append(prt)
		_apply_hair_variant(parts, start, hair_hi, hi_style)
		return
	# ② 头帽与未收录的旧款式：沿用 wardrobe / legacy 剪影
	if not HAIR_BALD.has(hair_id) and not HAIR_HEADWEAR.has(hair_id):
		for b in _hair_shell(HAIR_SHORT.has(hair_id)):
			var es: Array = b
			parts.append({"bone": "head",
				"center": Vector3(float(es[0]), Y_HEAD_BOTTOM + float(es[1]), float(es[2])),
				"size": Vector3(float(es[3]), float(es[4]), float(es[5])),
				"color": tokens.get(str(es[6]), hair), "slot": "hair"})
	var boxes: Array = WARDROBE.hair_boxes(hair_id)
	if not boxes.is_empty():
		for b in boxes:
			var e: Array = b
			parts.append({"bone": "head",
				"center": Vector3(float(e[0]), Y_HEAD_BOTTOM + float(e[1]), float(e[2])),
				"size": Vector3(float(e[3]), float(e[4]), float(e[5])),
				"color": tokens.get(str(e[6]), hair), "slot": "hair"})
	else:
		_add_hair_legacy(parts, hair_id, hair)
	_apply_hair_variant(parts, start, hair_hi, hi_style)

## 旧版发型的剪影（保留兼容；新发型请加到 avatar_wardrobe.gd 的数据表里）
static func _add_hair_legacy(parts: Array, hair_id: String, hair: Color) -> void:
	var cap_y := Y_HEAD_TOP - 0.030
	var back_y := Y_HEAD_TOP - 0.120
	var shade := hair.darkened(0.18)
	# 所有发型都有薄薄一层顶盖（除非剃光/兜帽）
	if hair_id != "hair_shaved" and hair_id != "hair_hood":
		parts.append({"bone": "head", "center": Vector3(0.0, cap_y, 0.002),
			"size": Vector3(0.204, 0.058, 0.212), "color": hair, "slot": "hair_top"})
	match hair_id:
		"hair_shaved":
			parts.append({"bone": "head", "center": Vector3(0.0, cap_y - 0.028, 0.002),
				"size": Vector3(0.198, 0.022, 0.206), "color": shade, "slot": "hair_stubble"})
		"hair_crop", "hair_undercut":
			parts.append({"bone": "head", "center": Vector3(0.0, back_y + 0.010, -0.088),
				"size": Vector3(0.192, 0.100, 0.060), "color": hair, "slot": "hair_back"})
			if hair_id == "hair_undercut":
				# 两侧推短：鬓角压一道浅色
				for side in [-1.0, 1.0]:
					parts.append({"bone": "head",
						"center": Vector3(float(side) * 0.100, Y_HEAD_BOTTOM + 0.150, -0.010),
						"size": Vector3(0.020, 0.120, 0.180), "color": shade, "slot": "hair_side"})
		"hair_part", "hair_bowl":
			var fringe := 0.078 if hair_id == "hair_part" else 0.120
			parts.append({"bone": "head", "center": Vector3(0.0, back_y + 0.010, -0.086),
				"size": Vector3(0.192, 0.110, 0.062), "color": hair, "slot": "hair_back"})
			parts.append({"bone": "head", "center": Vector3(0.0, Y_HEAD_TOP - 0.095, 0.096),
				"size": Vector3(0.186, fringe, 0.040), "color": hair, "slot": "hair_fringe"})
			if hair_id == "hair_part":
				parts.append({"bone": "head", "center": Vector3(0.030, cap_y - 0.010, 0.070),
					"size": Vector3(0.090, 0.030, 0.090), "color": hair.lightened(0.10), "slot": "hair_parting"})
		"hair_long_straight", "hair_long_wavy":
			var wave := 0.0 if hair_id == "hair_long_straight" else 0.014
			for i in range(4):
				parts.append({"bone": "head",
					"center": Vector3(sin(float(i) * 1.7) * wave, back_y - 0.060 - float(i) * 0.115, -0.092),
					"size": Vector3(0.190 - float(i) * 0.010, 0.120, 0.060),
					"color": hair if i == 0 else hair.darkened(0.06 * float(i)), "slot": "hair_long"})
			if hair_id == "hair_long_wavy":
				for side in [-1.0, 1.0]:
					parts.append({"bone": "head",
						"center": Vector3(float(side) * 0.104, Y_HEAD_BOTTOM + 0.060, 0.020),
						"size": Vector3(0.028, 0.230, 0.150), "color": hair.darkened(0.10), "slot": "hair_lock"})
		"hair_ponytail", "hair_tied_low":
			parts.append({"bone": "head", "center": Vector3(0.0, back_y + 0.012, -0.088),
				"size": Vector3(0.192, 0.108, 0.062), "color": hair, "slot": "hair_back"})
			var tie_y := Y_HEAD_TOP - (0.055 if hair_id == "hair_ponytail" else 0.170)
			parts.append({"bone": "head", "center": Vector3(0.0, tie_y, -0.100),
				"size": Vector3(0.052, 0.040, 0.052), "color": shade.lightened(0.10), "slot": "hair_tie"})
			var seg_n := 3
			for i in range(seg_n):
				parts.append({"bone": "head",
					"center": Vector3(0.0, tie_y - 0.058 - float(i) * 0.086,
						-0.108 - float(i) * (0.010 if hair_id == "hair_tied_low" else 0.024)),
					"size": Vector3(0.078 - float(i) * 0.012, 0.100, 0.066),
					"color": hair.darkened(0.05 * float(i)), "slot": "hair_tail"})
		"hair_bun":
			parts.append({"bone": "head", "center": Vector3(0.0, back_y + 0.010, -0.086),
				"size": Vector3(0.192, 0.104, 0.060), "color": hair, "slot": "hair_back"})
			parts.append({"bone": "head", "center": Vector3(0.0, Y_HEAD_TOP - 0.020, -0.128),
				"size": Vector3(0.108, 0.104, 0.104), "color": hair, "slot": "hair_bun"})
		"hair_braid":
			parts.append({"bone": "head", "center": Vector3(0.0, back_y + 0.010, -0.086),
				"size": Vector3(0.192, 0.104, 0.060), "color": hair, "slot": "hair_back"})
			for i in range(4):
				parts.append({"bone": "head",
					"center": Vector3(0.0, Y_HEAD_BOTTOM - 0.020 - float(i) * 0.082, -0.104),
					"size": Vector3(0.062 - float(i) * 0.008, 0.086, 0.058),
					"color": hair.darkened(0.04 * float(i)), "slot": "hair_braid"})
		"hair_curly":
			# 蓬松：一圈小球，比"帽壳"更有体积感
			for i in range(9):
				var ang := TAU * float(i) / 9.0
				parts.append({"bone": "head",
					"center": Vector3(cos(ang) * 0.094, cap_y + sin(ang) * 0.030 - 0.020, sin(ang) * 0.096),
					"size": Vector3(0.070, 0.070, 0.070), "color": hair, "slot": "hair_curl"})
			parts.append({"bone": "head", "center": Vector3(0.0, Y_HEAD_TOP + 0.020, -0.010),
				"size": Vector3(0.150, 0.070, 0.160), "color": hair, "slot": "hair_curl"})
		"hair_grey_streak":
			parts.append({"bone": "head", "center": Vector3(0.0, back_y + 0.010, -0.086),
				"size": Vector3(0.192, 0.108, 0.062), "color": hair, "slot": "hair_back"})
			parts.append({"bone": "head", "center": Vector3(-0.058, Y_HEAD_TOP - 0.078, 0.098),
				"size": Vector3(0.048, 0.120, 0.038), "color": hair.lightened(0.55), "slot": "hair_streak"})
		"hair_bob":
			# 齐耳短发：后脑一块 + 两侧内扣 + 齐额刘海
			parts.append({"bone": "head", "center": Vector3(0.0, back_y + 0.020, -0.088),
				"size": Vector3(0.196, 0.130, 0.062), "color": hair, "slot": "hair_back"})
			for sd in [-1.0, 1.0]:
				parts.append({"bone": "head",
					"center": Vector3(float(sd) * 0.098, Y_HEAD_BOTTOM + 0.108, -0.020),
					"size": Vector3(0.030, 0.150, 0.150), "color": hair, "slot": "hair_lock"})
			parts.append({"bone": "head", "center": Vector3(0.0, Y_HEAD_TOP - 0.098, 0.094),
				"size": Vector3(0.188, 0.086, 0.040), "color": hair, "slot": "hair_fringe"})
		"hair_topknot":
			parts.append({"bone": "head", "center": Vector3(0.0, back_y + 0.012, -0.086),
				"size": Vector3(0.192, 0.110, 0.062), "color": hair, "slot": "hair_back"})
			parts.append({"bone": "head", "center": Vector3(0.0, Y_HEAD_TOP + 0.042, -0.040),
				"size": Vector3(0.100, 0.098, 0.100), "color": hair, "slot": "hair_knot"})
			parts.append({"bone": "head", "center": Vector3(0.0, Y_HEAD_TOP + 0.002, -0.040),
				"size": Vector3(0.044, 0.030, 0.044), "color": shade.lightened(0.12), "slot": "hair_tie"})
		"hair_headscarf":
			# 头巾：包住颅顶与后颈，前面露出面部
			parts.append({"bone": "head", "center": Vector3(0.0, Y_HEAD_TOP - 0.016, -0.006),
				"size": Vector3(0.232, 0.104, 0.238), "color": hair, "slot": "hair_scarf"})
			parts.append({"bone": "head", "center": Vector3(0.0, Y_HEAD_BOTTOM + 0.070, -0.108),
				"size": Vector3(0.206, 0.210, 0.070), "color": hair.darkened(0.06), "slot": "hair_drape"})
			parts.append({"bone": "chest", "center": Vector3(0.0, Y_NECK - 0.028, -0.052),
				"size": Vector3(0.150, 0.090, 0.120), "color": hair.darkened(0.10), "slot": "hair_drape"})
		"hair_hood":
			# 兜帽：罩住头部与后颈
			parts.append({"bone": "head", "center": Vector3(0.0, Y_HEAD_TOP + 0.005, -0.020),
				"size": Vector3(0.240, 0.110, 0.250), "color": hair, "slot": "hood"})
			parts.append({"bone": "chest", "center": Vector3(0.0, Y_NECK - 0.010, -0.020),
				"size": Vector3(0.250, 0.120, 0.220), "color": hair.darkened(0.10), "slot": "hood"})




## 骨骼树定义：name → {parent, joint(世界坐标), }
## 关节坐标就是旋转轴心。动画只改这里的 rotation，几何整体跟着动。
static func rig_spec() -> Dictionary:
	return {
		"hips": {"parent": "", "joint": Vector3(0.0, Y_HIP, 0.0)},
	# 垂布专用骨：坐姿时可以单独上抬，避免跟着髋一起沉进大腿
	"hem": {"parent": "hips", "joint": Vector3(0.0, Y_HIP - 0.060, 0.0)},
		"spine": {"parent": "hips", "joint": Vector3(0.0, Y_HIP, 0.0)},
		"chest": {"parent": "spine", "joint": Vector3(0.0, Y_CHEST, 0.0)},
		"neck": {"parent": "chest", "joint": Vector3(0.0, Y_NECK, 0.0)},
		"head": {"parent": "neck", "joint": Vector3(0.0, Y_HEAD_BOTTOM, 0.0)},
		"thigh_l": {"parent": "hips", "joint": Vector3(-HIP_X, Y_HIP, 0.0)},
		"shin_l": {"parent": "thigh_l", "joint": Vector3(-HIP_X, Y_KNEE, 0.0)},
		"foot_l": {"parent": "shin_l", "joint": Vector3(-HIP_X, Y_ANKLE, 0.0)},
		"thigh_r": {"parent": "hips", "joint": Vector3(HIP_X, Y_HIP, 0.0)},
		"shin_r": {"parent": "thigh_r", "joint": Vector3(HIP_X, Y_KNEE, 0.0)},
		"foot_r": {"parent": "shin_r", "joint": Vector3(HIP_X, Y_ANKLE, 0.0)},
		"upperarm_l": {"parent": "chest", "joint": Vector3(-(SHOULDER_HALF + 0.004), Y_SHOULDER - 0.02, 0.0)},
		"forearm_l": {"parent": "upperarm_l", "joint": Vector3(-(SHOULDER_HALF + 0.004), ELBOW_Y, 0.0)},
		"hand_l": {"parent": "forearm_l", "joint": Vector3(-(SHOULDER_HALF + 0.004), WRIST_Y, 0.0)},
		"upperarm_r": {"parent": "chest", "joint": Vector3(SHOULDER_HALF + 0.004, Y_SHOULDER - 0.02, 0.0)},
		"forearm_r": {"parent": "upperarm_r", "joint": Vector3(SHOULDER_HALF + 0.004, ELBOW_Y, 0.0)},
		"hand_r": {"parent": "forearm_r", "joint": Vector3(SHOULDER_HALF + 0.004, WRIST_Y, 0.0)},
	}


	## 五官统一画在同一层"贴面"上（同一个 z），靠颜色分区表达。
static func _paint(parts: Array, x: float, y: float, w: float, h: float, col: Color,
		slot: String = "paint") -> void:
	parts.append({"bone": "head", "center": Vector3(x, y, 0.090),
		"size": Vector3(maxf(w, 0.005), maxf(h, 0.005), 0.028),
		"color": col, "slot": slot})


## 曲线形状：镜片/杏形。横向分 cols 列，每列高度按 sin 曲线变化，
## 两端收尖、中间最高——这正是"眼型"需要的轮廓，而不是一个矩形。
static func _paint_lens(parts: Array, cx: float, cy: float, w: float, h: float,
		col: Color, slot: String, cols: int = 7, upper: float = 1.0,
		lower: float = 0.74) -> void:
	var cw: float = w / float(maxi(1, cols))
	for i in range(cols):
		var t: float = (float(i) + 0.5) / float(cols)
		var k: float = pow(sin(PI * t), 0.55)
		var hh: float = maxf(0.0045, h * k)
		# 上睑比下睑饱满，所以中心略上移
		var ccy: float = cy + hh * 0.25 * (upper - lower)
		_paint(parts, cx - w * 0.5 + cw * (float(i) + 0.5), ccy, cw * 1.08, hh,
			col, slot)


## 眉：从眉心（内端）沿 dir 方向逐段向右/左画，左右天然对称。
static func _paint_brow(parts: Array, inner_x: float, y: float, length: float,
		dir: float, prof_dy: Array, prof_th: Array, base_h: float,
		col: Color) -> void:
	var n: int = prof_dy.size()
	if n <= 0:
		return
	var cw: float = length / float(n)
	for i in range(n):
		_paint(parts, inner_x + dir * cw * (float(i) + 0.5),
			y + float(prof_dy[i]), cw * 1.08,
			maxf(0.0035, base_h * float(prof_th[i])), col, "brow")


## 曲线形状：按给定的偏移/厚度数组逐段绘制（用于眉毛和嘴唇）。
## prof_dy 与 prof_h 长度一致，索引 0 = 内端/左端。
static func _paint_profile(parts: Array, cx: float, cy: float, w: float,
		prof_dy: Array, prof_h: Array, col: Color, slot: String,
		corner: float = 0.0) -> void:
	var n: int = prof_dy.size()
	if n <= 0:
		return
	var cw: float = w / float(n)
	for i in range(n):
		var t: float = (float(i) + 0.5) / float(n)
		# 嘴角/眉尾的整体倾斜：越靠两端偏移越大
		var edge: float = absf(t - 0.5) * 2.0
		_paint(parts, cx - w * 0.5 + cw * (float(i) + 0.5),
			cy + float(prof_dy[i]) + corner * edge, cw * 1.06,
			maxf(0.0035, float(prof_h[i])), col, slot)

## 脸部：贴面绘制。**不是所有人都是可爱风**——眼睛大小、虹膜占比、腮红、
## 唇厚、皱纹、上眼睑下垂、眼袋全部由 age（0 年轻 ~ 1 老年）和体型共同决定。
## 儿童/青年偏大眼、淡腮红；中年开始眼睑下压、眼袋出现；老年眉加重、唇变薄。
static func _build_face(parts: Array, avatar: Dictionary, skin: Color, head_cy: float,
		shape: Dictionary = {}, hair_col: Color = Color(0.14, 0.12, 0.11)) -> void:
	var fsp: Dictionary = shape.get("params", {}) if not shape.is_empty() else {}
	var chin_len: float = float(fsp.get("chin_len", 1.0))
	var face_ref := face_refine_for(str(avatar.get("sex", "neutral")))
	var aes := aesthetic_params(avatar)
	var tr := face_traits(avatar)
	var ep: Dictionary = eye_style_for(avatar)["params"]
	var brow_p: Dictionary = eyebrow_style_for(avatar)["params"]
	var age: float = age_for(avatar)
	# 体型修正：敦实/腹型脸更圆更软，瘦高脸更窄更骨感
	var arch: Dictionary = archetype_for(avatar)
	var arch_label := str(arch.get("label", ""))
	var plump := 0.0
	if arch_label == "矮壮敦实" or arch_label == "腹部隆起":
		plump = 1.0
	elif arch_label == "瘦高单薄":
		plump = -1.0

	var eye_y: float = Y_HEAD_BOTTOM + 0.136 - age * 0.004
	var widen: float = float(tr.widen) * 0.5
	# 年龄越大：眼白偏灰、虹膜对比降低
	var sclera: Color = Color(0.955, 0.945, 0.925).lerp(Color(0.88, 0.87, 0.85), age * 0.7)
	var line_col: Color = hair_col.darkened(0.28).lerp(Color(0.09, 0.07, 0.09), 0.50)
	var iris_col: Color = iris_color_for(avatar).lerp(Color(0.30, 0.27, 0.25), age * 0.45)
	# 唇：越老越薄越淡
	var lip_amt: float = lerpf(0.34, 0.12, age)
	var lip_col: Color = skin.lerp(Color(0.90, 0.50, 0.52), lip_amt).darkened(0.16)

	# ── 眼：大眼是年轻特征，随年龄收缩 ──
	# 表情影响眼睛开合，但不超过年龄设定的范围
	var expr := expression_for(avatar)
	var ex_p: Dictionary = expr["params"]
	var eye_open: float = float(ex_p.get("eye", 1.0))
	var eye_ws: float = lerpf(1.03, 0.82, age) * (1.0 + plump * 0.02)
	var eye_hs: float = lerpf(1.03, 0.72, age) * eye_open
	var eye_w: float = 0.050 * float(ep.get("w", 1.0)) * eye_ws
	var eye_h: float = 0.021 * float(ep.get("h", 1.0)) * eye_hs
	var iris_ratio: float = lerpf(0.84, 0.66, age)
	var lash_t: float = lerpf(0.0052, 0.0034, age)
	for sd in [-1.0, 1.0]:
		var ex: float = float(sd) * (0.040 + widen)
		# 眼白：杏形（两端收尖、中间最高）
		_paint_lens(parts, ex, eye_y, eye_w, eye_h, sclera, "sclera", 7, 1.0, 0.74)
		# 虹膜：同样是镜片形，但更小、更圆
		var iw: float = eye_w * float(ep.get("iris", 1.0)) * iris_ratio
		var ih: float = eye_h * 0.94
		_paint_lens(parts, ex, eye_y - 0.001, iw, ih, iris_col, "iris", 5, 1.0, 0.92)
		# 瞳孔
		_paint_lens(parts, ex, eye_y - 0.002, iw * 0.46, ih * 0.54,
			iris_col.darkened(0.55), "pupil", 3, 1.0, 0.95)
		# 高光：偏上内侧一点，眼睛立刻"活"
		if age < 0.82:
			var gs: float = maxf(0.006, lerpf(0.011, 0.006, age))
			_paint(parts, ex - 0.006 * float(sd), eye_y + ih * 0.22, gs, gs,
				Color(1.0, 1.0, 1.0), "eye_glint")
		# 上睫毛：沿上睑弧线逐段铺，中段最厚、两端收细
		var lash_dy := [0.0090, 0.0125, 0.0140, 0.0145, 0.0140, 0.0125, 0.0090]
		var lash_h := [lash_t * 0.55, lash_t * 0.95, lash_t * 1.20,
			lash_t * 1.20, lash_t * 1.20, lash_t * 0.95, lash_t * 0.55]
		_paint_profile(parts, ex, eye_y, eye_w * 1.04, lash_dy, lash_h,
			line_col, "lash")
		# 下睑：淡而细，只走中段
		var lower_dy := [0.0, -0.0105, -0.0128, -0.0134, -0.0128, -0.0105, 0.0]
		var lower_h := [0.001, 0.0030, 0.0038, 0.0040, 0.0038, 0.0030, 0.001]
		_paint_profile(parts, ex, eye_y, eye_w * 0.92, lower_dy, lower_h,
			line_col.lightened(0.34), "lid_lower")
		# 眼睑下压：中年起压住上缘
		if age > 0.40:
			var hood: float = (age - 0.40) / 0.60 * eye_h * 0.34
			_paint_lens(parts, ex, eye_y + eye_h * 0.34 - hood * 0.5,
				eye_w * 1.02, hood * 2.0, skin.lightened(0.01),
				"eyelid_hood", 5, 1.0, 0.9)
		# 眼袋
		if age > 0.55:
			_paint(parts, ex, eye_y - eye_h * 0.5 - 0.008, eye_w * 0.84, 0.007,
				skin.darkened(0.08 + age * 0.10), "eye_bag")

	# ── 眉：**四段弧线**（内端低 → 眉峰 → 眉尾收细），不再是一根横条 ──
	# 每段给 [相对眉心的 x 比例, 段宽比例, 高度偏移, 厚度比例]，x 正值=外端。
	var brow_col: Color = line_col.lightened(0.20 - age * 0.08)
	# 6 段：内端粗、眉峰最高、眉尾收细。从眉心向外画，左右对称。
	var brow_dy := [0.0000, 0.0028, 0.0052, 0.0062, 0.0046, 0.0016]
	var brow_th := [1.00, 0.95, 0.86, 0.72, 0.52, 0.30]
	for sd in [-1.0, 1.0]:
		var bx: float = float(sd) * (0.040 + widen)
		var tilt: float = float(brow_p.get("tilt", 0.0)) * 0.45
		var bw: float = 0.052 * float(brow_p.get("len", 1.0)) * lerpf(1.0, 1.08, age)
		var bhh: float = (0.0058 + float(brow_p.get("thick", 0.0)) * 0.4) \
			* lerpf(0.95, 1.30, age)
		var by: float = eye_y + 0.0295 - age * 0.002 + tilt * float(sd)
		var dys: Array = []
		var ths: Array = []
		for i in range(6):
			var t: float = (float(i) + 0.5) / 6.0
			var side_off: float = float(ex_p.get("brow_in", 0.0)) if t < 0.5 \
				else float(ex_p.get("brow_out", 0.0))
			dys.append(float(brow_dy[i]) * lerpf(1.0, 1.15, age) + side_off)
			ths.append(float(brow_th[i]))
		# 眉心：靠近鼻梁一侧
		var inner_x: float = bx - float(sd) * bw * 0.5
		_paint_brow(parts, inner_x, by, bw, float(sd), dys, ths, bhh, brow_col)

	# ── 鼻：只画不建模 ──
	_paint(parts, 0.0, eye_y - 0.028, 0.013, 0.009, skin.darkened(0.16), "nose")
	_paint(parts, 0.0, eye_y - 0.023, 0.009, 0.006, skin.lightened(0.12), "nose")

	# ── 嘴：丘比特弓上唇 + 饱满下唇 + 收细嘴角 ──
	var my: float = eye_y - 0.048 * chin_len
	var mw_mul: float = float(ex_p.get("mouth_w", 1.0))
	var corner: float = float(ex_p.get("corner_dy", 0.0))
	var mw2: float = lerpf(0.034, 0.040, age) * mw_mul
	# 上唇：中央凹陷、两侧小峰（丘比特弓）
	var up_dy := [0.0016, 0.0044, 0.0052, 0.0022, 0.0052, 0.0044, 0.0016]
	var up_h := [0.0022, 0.0032, 0.0036, 0.0026, 0.0036, 0.0032, 0.0022]
	_paint_profile(parts, 0.0, my + 0.001, mw2, up_dy, up_h,
		lip_col.darkened(0.06), "mouth_upper", corner)
	# 唇缝
	_paint_profile(parts, 0.0, my, mw2 * 0.92,
		[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
		[0.0028, 0.0030, 0.0032, 0.0034, 0.0032, 0.0030, 0.0028],
		lip_col.darkened(0.30), "mouth_line", corner * 0.8)
	# 下唇：中央最厚，年轻角色更饱满
	if age < 0.72:
		var lo_dy := [-0.0042, -0.0066, -0.0080, -0.0086, -0.0080, -0.0066, -0.0042]
		var lo_h := [0.0022, 0.0038, 0.0050, 0.0056, 0.0050, 0.0038, 0.0022]
		var lo_mul: float = lerpf(1.0, 0.55, age)
		var lo_h2: Array = []
		for h in lo_h:
			lo_h2.append(float(h) * lo_mul)
		_paint_profile(parts, 0.0, my, mw2 * 0.86, lo_dy, lo_h2,
			lip_col.lightened(0.12), "lip_lower", corner * 0.85)

	# ── 腮红：只有年轻角色，而且很淡 ──
	if age < 0.42:
		var blush_amt: float = (0.42 - age) / 0.42 * 0.20
		var blush_col: Color = skin.lerp(Color(0.96, 0.60, 0.60), blush_amt)
		for sd in [-1.0, 1.0]:
			_paint(parts, float(sd) * 0.054, eye_y - 0.030, 0.020, 0.009,
				blush_col, "cheek_shadow")

	# ── 皱纹：按年龄分层，老年才有明显纹路 ──
	if age > 0.52:
		var wc: Color = skin.darkened(0.11)
		_paint(parts, 0.0, eye_y + 0.062, 0.072, 0.004, wc, "crease")
	if age > 0.66:
		var wc2: Color = skin.darkened(0.11)
		for sd in [-1.0, 1.0]:
			_paint(parts, float(sd) * 0.032, my + 0.020, 0.006, 0.024, wc2, "crease")
	# 眼尾纹：最老的阶段
	if age > 0.74:
		for sd in [-1.0, 1.0]:
			_paint(parts, float(sd) * (0.040 + widen + eye_w * 0.55),
				eye_y + 0.006, 0.010, 0.005, skin.darkened(0.10), "crease")

## 非手动的面部差异（探针与烘库共用）：五个确定性参数
static func face_traits(avatar: Dictionary) -> Dictionary:
	var key := str(avatar.get("face_style", "")) + str(avatar.get("hair", {})) \
		+ str(avatar.get("clothing", {})) + str(avatar.get("sex", ""))
	var hsh := absi(key.hash())
	return {"widen": float(hsh % 5) * 0.004, "brow": float((hsh / 5) % 4) * 0.004,
		"nose": float((hsh / 20) % 4) * 0.006, "lip": float((hsh / 80) % 4) * 0.003}


## ── 体型原型：8 种可辨认骨架 ──
## 用户选定：矮壮敦实 / 宽肩窄臀 / 瘦高单薄 / 驼背前含 / 佝偻弓背 /
##           不对称伤残 / 肌肉厚背 / 窄肩宽臀
## 每个原型是一组乘数 + 姿态偏移；不指定时按 avatar 哈希确定性地挑一个。
const BODY_ARCHETYPES := {
	"stocky": {"label": "矮壮敦实", "shoulder": 1.06, "hip": 1.09, "limb": 0.90,
		"chest": 1.08, "build": 1.14, "height": 0.94, "leg": 0.94, "lean": 0.010},
	"broad_shoulder": {"label": "宽肩窄臀", "shoulder": 1.16, "hip": 0.90,
		"limb": 1.05, "chest": 1.10, "build": 1.02, "height": 1.02, "leg": 1.03},
	"lanky": {"label": "瘦高单薄", "shoulder": 0.94, "hip": 0.94, "limb": 0.88,
		"chest": 0.92, "build": 0.84, "height": 1.06, "leg": 1.08, "lean": 0.014},
	"slouched": {"label": "驼背前含", "shoulder": 0.97, "hip": 1.0, "limb": 0.96,
		"chest": 0.94, "build": 0.96, "hunch": 0.030, "lean": 0.030, "head_fwd": 0.030},
	"hunched": {"label": "佝偻弓背", "shoulder": 0.93, "hip": 1.04, "limb": 0.92,
		"chest": 0.90, "build": 0.92, "height": 0.94, "leg": 0.92,
		"hunch": 0.055, "lean": 0.055, "head_fwd": 0.052},
	"asymmetric": {"label": "不对称 / 伤残", "shoulder": 1.0, "hip": 1.0, "limb": 0.98,
		"chest": 1.0, "build": 1.0, "asym": 0.026, "lean": 0.012},
	"muscular": {"label": "肌肉厚背", "shoulder": 1.13, "hip": 1.02, "limb": 1.12,
		"chest": 1.14, "build": 1.10, "height": 1.01, "leg": 1.02},
	"pear": {"label": "窄肩宽臀", "shoulder": 0.92, "hip": 1.13, "limb": 1.02,
		"chest": 0.96, "build": 1.04, "leg": 0.98},
}

## 确定性地选一个体型：显式指定优先，否则用 avatar 的稳定哈希
static func archetype_for(avatar: Dictionary) -> Dictionary:
	var explicit := str(avatar.get("build_type", ""))
	var key := explicit if explicit != "" else \
		str(avatar.get("id", "")) + str(avatar.get("hair", {})) + str(avatar.get("clothing", {}))
	var ids: Array = BODY_ARCHETYPES.keys()
	ids.sort()  # 排序保证跨平台一致
	var idx: int = absi(key.hash()) % ids.size()
	var id := str(ids[idx])
	if explicit != "" and BODY_ARCHETYPES.has(explicit):
		id = explicit
	return {"id": id, "label": str(BODY_ARCHETYPES[id].get("label", id)),
		"params": BODY_ARCHETYPES[id]}

## ── 脸型：9 种轮廓参数 ──
## jaw_w/cheek_w/chin_w/forehead_w 为相对头宽的乘数；chin_len 为下巴长度；
## flat 表示下颌更方（方脸/宽颌），round 表示脸颊更鼓（圆脸）。
const FACE_SHAPES := {
	"round": {"label": "圆脸", "jaw_w": 1.02, "cheek_w": 1.10, "chin_w": 0.94,
		"forehead_w": 1.00, "chin_len": 0.86, "round": 1.0},
	"long": {"label": "长脸", "jaw_w": 0.94, "cheek_w": 0.96, "chin_w": 0.88,
		"forehead_w": 0.98, "chin_len": 1.18, "round": 0.0},
	"square": {"label": "方脸", "jaw_w": 1.10, "cheek_w": 1.02, "chin_w": 1.06,
		"forehead_w": 1.02, "chin_len": 0.96, "flat": 1.0},
	"oval": {"label": "鹅蛋脸", "jaw_w": 0.98, "cheek_w": 1.02, "chin_w": 0.92,
		"forehead_w": 1.00, "chin_len": 1.02},
	"pointed": {"label": "尖颌", "jaw_w": 0.86, "cheek_w": 0.98, "chin_w": 0.70,
		"forehead_w": 1.00, "chin_len": 1.10},
	"high_cheek": {"label": "高颧骨", "jaw_w": 0.94, "cheek_w": 1.12, "chin_w": 0.90,
		"forehead_w": 0.96, "chin_len": 1.00, "cheek_y": 1.0},
	"heavy_chin": {"label": "厚下巴", "jaw_w": 1.04, "cheek_w": 1.00, "chin_w": 1.10,
		"forehead_w": 0.98, "chin_len": 1.14, "chin_deep": 1.0},
	"wide_jaw": {"label": "宽颌", "jaw_w": 1.16, "cheek_w": 1.04, "chin_w": 1.10,
		"forehead_w": 1.02, "chin_len": 0.94, "flat": 1.0},
	"diamond": {"label": "菱形脸", "jaw_w": 0.88, "cheek_w": 1.14, "chin_w": 0.80,
		"forehead_w": 0.92, "chin_len": 1.06, "cheek_y": 1.0},
}

## 人种（文化）→ 脸型权重。用户要求"脸型和其人种特征相关联"，
## 权重显式写出，便于以后调；缺省文化走 default。
const CULTURE_FACE_WEIGHTS := {
	"zh_mainland": {"square": 3, "oval": 3, "round": 3, "long": 2, "wide_jaw": 2,
		"heavy_chin": 2, "high_cheek": 1, "pointed": 1, "diamond": 1},
	"zh_south": {"oval": 4, "round": 3, "pointed": 3, "diamond": 2, "long": 2,
		"square": 1, "high_cheek": 1, "wide_jaw": 1, "heavy_chin": 1},
	"slavic": {"square": 3, "high_cheek": 3, "oval": 3, "long": 2, "wide_jaw": 2,
		"pointed": 1, "round": 1, "heavy_chin": 1, "diamond": 1},
	"latin_west": {"oval": 3, "long": 3, "high_cheek": 2, "square": 2, "pointed": 2,
		"round": 2, "diamond": 1, "wide_jaw": 1, "heavy_chin": 1},
	"default": {"oval": 3, "round": 2, "square": 2, "long": 2, "pointed": 1,
		"high_cheek": 1, "heavy_chin": 1, "wide_jaw": 1, "diamond": 1},
}

## 按文化权重确定性地选脸型（同一角色稳定不变）
static func face_shape_for(avatar: Dictionary) -> Dictionary:
	var explicit := str(avatar.get("face_shape", ""))
	if explicit != "" and FACE_SHAPES.has(explicit):
		return {"id": explicit, "params": FACE_SHAPES[explicit]}
	var culture := str(avatar.get("culture", "default"))
	var w: Dictionary = CULTURE_FACE_WEIGHTS.get(culture, CULTURE_FACE_WEIGHTS["default"])
	var ids: Array = w.keys()
	ids.sort()
	var total := 0
	for k in ids:
		total += int(w[k])
	if total <= 0:
		total = 1
	var key := str(avatar.get("id", "")) + str(avatar.get("hair", {})) \
		+ str(avatar.get("sex", "")) + culture
	var pick := absi(key.hash()) % total
	var acc := 0
	var chosen := str(ids[0])
	for k in ids:
		acc += int(w[k])
		if pick < acc:
			chosen = str(k)
			break
	return {"id": chosen, "params": FACE_SHAPES[chosen]}

## 提高饱和度（"高饱和"配色档）：在 HSV 空间乘饱和度与明度
static func boost_saturation(c: Color, sat: float = 1.25, val: float = 1.03) -> Color:
	# 全身视角下 ×1.70 的饱和度像塑料，收敛到 1.25 并把结果夹在 0.82
	return Color.from_hsv(c.h, minf(clampf(c.s * sat, 0.0, 1.0), 0.82),
		clampf(c.v * val, 0.0, 1.0), c.a)

## ── 眼睛样式：10 种 ──
## h/w 相对基准、iris 虹膜大小、slant 外眼角上(+)下(-)扬、lid 上眼皮厚、
## lower 下眼睑（卧蚕/眼袋）、round 圆眼程度
const EYE_STYLES := {
	"round": {"label": "圆眼", "h": 1.22, "w": 1.06, "iris": 1.12, "lid": 0.000},
	"almond": {"label": "杏眼", "h": 1.02, "w": 1.04, "iris": 1.00, "lid": 0.002},
	"narrow": {"label": "细长眼", "h": 0.74, "w": 1.14, "iris": 0.92, "lid": 0.003},
	"sharp": {"label": "上挑眼", "h": 0.88, "w": 1.06, "iris": 0.96, "slant": 0.007},
	"droopy": {"label": "下垂眼", "h": 0.94, "w": 1.02, "iris": 1.00, "slant": -0.007},
	"heavy_lid": {"label": "厚眼皮", "h": 0.90, "w": 1.00, "iris": 0.96, "lid": 0.008},
	"single_lid": {"label": "单眼皮", "h": 0.86, "w": 1.04, "iris": 0.94, "lid": 0.006,
		"slant": 0.003},
	"big": {"label": "大眼", "h": 1.32, "w": 1.16, "iris": 1.20, "lid": 0.000},
	"small": {"label": "小眼", "h": 0.80, "w": 0.90, "iris": 0.86, "lid": 0.002},
	"tired": {"label": "疲惫眼", "h": 0.84, "w": 1.00, "iris": 0.92, "lid": 0.005,
		"lower": 0.008},
}

## ── 眉型样式：8 种 ──
## tilt 整体倾斜（外端相对内端的高度）、arch 眉峰高度、thick 额外厚度、
## len 长度乘数、dark 加深程度
const BROW_STYLES := {
	"straight": {"label": "平眉", "tilt": 0.000, "thick": 0.000, "len": 1.00, "dark": 0.34},
	"arched": {"label": "拱眉", "tilt": 0.002, "arch": 0.006, "thick": 0.000, "len": 0.96,
		"dark": 0.36},
	"thin": {"label": "细眉", "tilt": 0.001, "thick": -0.006, "len": 1.02, "dark": 0.30},
	"thick": {"label": "浓眉", "tilt": 0.000, "thick": 0.008, "len": 1.00, "dark": 0.44},
	"angled": {"label": "剑眉", "tilt": 0.008, "thick": 0.004, "len": 1.06, "dark": 0.42},
	"worried": {"label": "八字眉", "tilt": -0.007, "thick": 0.000, "len": 0.98, "dark": 0.32},
	"bushy": {"label": "粗眉", "tilt": 0.001, "thick": 0.011, "len": 1.04, "dark": 0.40},
	"high": {"label": "高挑眉", "tilt": 0.005, "arch": 0.009, "thick": -0.002, "len": 0.94,
		"dark": 0.34},
}

## 眼睛样式：按 avatar 哈希确定性选择（同人稳定）
static func eye_style_for(avatar: Dictionary) -> Dictionary:
	var explicit := str(avatar.get("eye_style", ""))
	var ids: Array = EYE_STYLES.keys()
	ids.sort()
	var key := str(avatar.get("id", "")) + str(avatar.get("hair", {})) \
		+ str(avatar.get("sex", "")) + "eye"
	var id := str(ids[absi(key.hash()) % ids.size()])
	if explicit != "" and EYE_STYLES.has(explicit):
		id = explicit
	return {"id": id, "params": EYE_STYLES[id]}

## 眉型：确定性选择
static func eyebrow_style_for(avatar: Dictionary) -> Dictionary:
	var explicit := str(avatar.get("brow_style", ""))
	var ids: Array = BROW_STYLES.keys()
	ids.sort()
	var key := str(avatar.get("id", "")) + str(avatar.get("sex", "")) + "brow"
	var id := str(ids[absi(key.hash()) % ids.size()])
	if explicit != "" and BROW_STYLES.has(explicit):
		id = explicit
	return {"id": id, "params": BROW_STYLES[id]}

## ── 虹膜颜色：6 种，与肤色、性别都无关（用户要"彩色虹膜"）──
const IRIS_COLORS := [
	Color(0.20, 0.13, 0.09),  # 深棕
	Color(0.26, 0.20, 0.11),  # 琥珀
	Color(0.16, 0.26, 0.20),  # 橄榄绿
	Color(0.20, 0.30, 0.38),  # 灰蓝
	Color(0.32, 0.34, 0.36),  # 冷灰
	Color(0.30, 0.18, 0.26),  # 紫褐
]

static func iris_color_for(avatar: Dictionary) -> Color:
	var explicit := str(avatar.get("iris_color", ""))
	if explicit != "":
		return Color(explicit)
	var key := str(avatar.get("id", "")) + str(avatar.get("sex", "")) + "iris"
	return IRIS_COLORS[absi(key.hash()) % IRIS_COLORS.size()]

## ── 体块膨胀参数：按体型/性别/胖瘦算，全部可调（用户要求"不写死"）──
## 单位米。返回前后方向的膨胀量：bust 前、abdomen 前、buttock 后、
## ridge 背沟两侧、scapula 肩胛、clav 锁骨窝深度、rib 肋弓阶差。
static func volume_params(arch_p: Dictionary, sex: String, build: float) -> Dictionary:
	# 基础量：女性胸部更明显、男性胸廓更宽但正面平；全都随 build 放大
	var bust := 0.030
	var abd := 0.016
	var butt := 0.026
	if sex == "female":
		bust = 0.042
		butt = 0.034
		abd = 0.012
	elif sex == "male":
		bust = 0.014
		butt = 0.020
		abd = 0.020
	# 体型修正：肌肉厚背胸廓更厚、瘦高单薄更平、矮壮腹部更鼓、孕妇/隆起腹部大
	match str(arch_p.get("label", "")):
		"肌肉厚背":
			bust *= 1.30
			abd *= 0.80
		"瘦高单薄":
			bust *= 0.62
			abd *= 0.60
			butt *= 0.75
		"矮壮敦实":
			abd *= 1.55
			butt *= 1.20
		"窄肩宽臀":
			butt *= 1.45
		"宽肩窄臀":
			bust *= 1.10
			butt *= 0.72
	# 胖瘦整体缩放（build 0.84~1.30）
	var fat := clampf((build - 0.95) * 1.8 + 1.0, 0.6, 1.6)
	bust *= fat
	abd *= fat
	butt *= fat
	return {
		"bust": clampf(bust, 0.0, 0.075),
		"abdomen": clampf(abd, 0.0, 0.070),
		"buttock": clampf(butt, 0.0, 0.075),
		"scapula": 0.012,
		"clav": 0.010,
		"rib": 0.008,
		"back_groove": 0.010,
	}

## 高斯隆起：中心 c、半宽 w，返回 0..1
static func _bulge(y: float, c: float, w: float) -> float:
	var t := (y - c) / maxf(w, 0.001)
	return exp(-t * t)

## ── 领子：按服装样式给不同的环绕结构 ──
## 每种领子返回 [dx, dy, dz, sx, sy, sz, token]，dy 相对 Y_NECK（向下为负），
## 并且**必须包含后颈那一块**（用户要求"完整环绕脖子，不是正面贴片"）。
const COLLARS := {
	# 立领：环颈一圈，正面留开口
	"stand": {"h": 0.075, "front_gap": 0.030, "flip": 0.0},
	# 翻领：前高后低，后颈立起再翻下
	"lapel": {"h": 0.060, "front_gap": 0.050, "flip": 0.030},
	# 披肩领：整圈厚，最宽
	"shawl": {"h": 0.085, "front_gap": 0.070, "flip": 0.020, "wide": 1.25},
	# 圆领：低矮一圈，包住领口
	"crew": {"h": 0.040, "front_gap": 0.060, "flip": 0.0},
	# 无领
	"none": {"h": 0.0, "front_gap": 0.0, "flip": 0.0},
}

## 服装 → 领型（按样式设计，不搞统一方案）
const GARMENT_COLLAR := {
	"cloth_labcoat": "lapel",
	"cloth_uniform": "stand",
	"cloth_sweater": "crew",
	"cloth_hoodie": "shawl",
	"cloth_shirt_rolled": "lapel",
	"cloth_poncho": "none",
	"cloth_scrubs": "crew",
	"cloth_quilted_vest": "stand",
	"cloth_leather_apron": "none",
	"cloth_hi_vis": "crew",
	"cloth_cloak_patch": "shawl",
	"cloth_bathrobe": "shawl",
	"cloth_circus_stripe": "crew",
	"cloth_flower_shirt": "lapel",
	"cloth_suspenders": "none",
	"cloth_fringe_poncho": "none",
	"cloth_sequin_cape": "shawl",
	"cloth_dress_floral": "crew",
	"cloth_dress_slip": "none",
	"cloth_skirt_pleated": "none",
	"cloth_skirt_long": "none",
	"cloth_skirt_a_line": "none",
	"cloth_tutu": "none",
	"cloth_apron_frill": "crew",
	"cloth_puffer": "stand",
	"cloth_sash": "none",
	"cloth_scarf": "none",
	"cloth_corsage": "none",
	"cloth_coverall": "crew",
	"cloth_jacket": "lapel",
	"cloth_coat_long": "lapel",
	"cloth_coat_short": "lapel",
	"cloth_apron": "none",
	"cloth_layered": "crew",
	"cloth_loose": "crew",
	"cloth_tunic": "crew",
	"cloth_vest": "crew",
	"cloth_overalls": "crew",
}

## 生成领子几何：后片 + 左右侧片 + 前左右片（按 front_gap 决定开口宽度）
## 这样从背后看也有领子，不会"只有正面一块贴片"
static func collar_boxes(cloth_id: String) -> Array:
	var style := str(GARMENT_COLLAR.get(cloth_id, "crew"))
	var cfg: Dictionary = COLLARS.get(style, COLLARS["crew"])
	var h := float(cfg.get("h", 0.0))
	if h <= 0.0:
		return []
	var gap := float(cfg.get("front_gap", 0.05))
	var flip := float(cfg.get("flip", 0.0))
	var wide := float(cfg.get("wide", 1.0))
	var r := 0.098 * wide      # 环颈半径（半宽）
	var depth := 0.096 * wide
	var th := 0.030            # 领子厚度
	var out: Array = []
	# 后片（绕到后颈）
	out.append([0.0, -0.010, -depth, r * 2.0, h, th, "cloth_dark"])
	# 左右侧片
	out.append([-r, -0.010, 0.0, th, h, depth * 2.0, "cloth_dark"])
	out.append([r, -0.010, 0.0, th, h, depth * 2.0, "cloth_dark"])
	# 前左右片：中间留 gap
	var front_w := (r * 2.0 - gap) * 0.5
	out.append([-(gap * 0.5 + front_w * 0.5), -0.010, depth, front_w, h, th, "cloth"])
	out.append([gap * 0.5 + front_w * 0.5, -0.010, depth, front_w, h, th, "cloth"])
	# 翻折：前片向外翻一层（翻领效果）
	if flip > 0.0:
		out.append([-(gap * 0.5 + front_w * 0.5), -0.010 - h * 0.5, depth + 0.014,
			front_w * 1.05, flip, th * 0.7, "cloth_light"])
		out.append([gap * 0.5 + front_w * 0.5, -0.010 - h * 0.5, depth + 0.014,
			front_w * 1.05, flip, th * 0.7, "cloth_light"])
	return out

## ── 肤色：8 档（冷白 → 深暖），按文化加权，不再是全游戏一个肤色 ──
const SKIN_TONES := [
	{"id": "pale_cool", "label": "冷白", "color": Color(0.93, 0.86, 0.81)},
	{"id": "fair", "label": "白皙", "color": Color(0.90, 0.80, 0.71)},
	{"id": "light_warm", "label": "浅暖", "color": Color(0.86, 0.74, 0.62)},
	{"id": "medium", "label": "中调", "color": Color(0.78, 0.65, 0.53)},
	{"id": "olive", "label": "橄榄", "color": Color(0.745, 0.645, 0.495)},
	{"id": "tan", "label": "小麦", "color": Color(0.720, 0.575, 0.430)},
	{"id": "brown", "label": "棕色", "color": Color(0.585, 0.435, 0.315)},
	{"id": "deep", "label": "深棕", "color": Color(0.450, 0.330, 0.245)},
]

## 文化 → 肤色权重（显式可调）
const CULTURE_SKIN_WEIGHTS := {
	"zh_mainland": {"pale_cool": 1, "fair": 3, "light_warm": 4, "medium": 3,
		"olive": 2, "tan": 1, "brown": 1, "deep": 0},
	"zh_south": {"pale_cool": 0, "fair": 1, "light_warm": 3, "medium": 4,
		"olive": 3, "tan": 3, "brown": 2, "deep": 1},
	"slavic": {"pale_cool": 4, "fair": 4, "light_warm": 2, "medium": 1,
		"olive": 1, "tan": 0, "brown": 0, "deep": 0},
	"latin_west": {"pale_cool": 1, "fair": 2, "light_warm": 3, "medium": 3,
		"olive": 3, "tan": 2, "brown": 1, "deep": 0},
	"default": {"pale_cool": 1, "fair": 2, "light_warm": 3, "medium": 3,
		"olive": 2, "tan": 2, "brown": 1, "deep": 1},
}

## 按文化权重确定性取肤色
static func skin_tone_for(avatar: Dictionary) -> Color:
	var explicit := str(avatar.get("skin_color", ""))
	if explicit != "":
		return Color(explicit)
	var culture := str(avatar.get("culture", "default"))
	var w: Dictionary = CULTURE_SKIN_WEIGHTS.get(culture, CULTURE_SKIN_WEIGHTS["default"])
	var ids: Array = w.keys()
	ids.sort()
	var total := 0
	for k in ids:
		total += int(w[k])
	if total <= 0:
		total = 1
	var key := str(avatar.get("id", "")) + str(avatar.get("hair", {})) + "skin" + culture
	var pick := absi(key.hash()) % total
	var acc := 0
	var chosen := "medium"
	for k in ids:
		acc += int(w[k])
		if pick < acc:
			chosen = str(k)
			break
	for t in SKIN_TONES:
		if str((t as Dictionary).id) == chosen:
			return (t as Dictionary).color
	return Color(0.78, 0.65, 0.53)

## ── 美型感参数：对称度 / 五官大小 / 皮肤质感 / 轮廓清晰度 ──
## 用户要的"美型感特征"在这里显式化：
##  symmetry 0.86~1.0（越接近 1 越对称，不对称会明显歪）
##  feature 0.88~1.12（五官整体大小）
##  smooth 0.0~1.0（皮肤质感：1=光滑，0=沧桑/有纹）
##  sharp 0.0~1.0（轮廓清晰度：1=骨感分明，0=柔和）
##  lash 0.0~1.0（睫毛/眉眼浓度）
## 年龄（0=年轻成年人，1=老年）。确定性、按 id 分布，且整体偏年轻：
## 疗养院里多数人是 25~50 岁，少数才是老年。
static func age_for(avatar: Dictionary) -> float:
	var explicit := float(avatar.get("age_ratio", -1.0))
	if explicit >= 0.0:
		return clampf(explicit, 0.0, 1.0)
	var key := str(avatar.get("id", "")) + str(avatar.get("sex", "")) + "age"
	var u := float(absi(key.hash()) % 1000) / 1000.0
	# u^2 让小值更密集 → 大多数人年轻，老年是少数
	return clampf(pow(u, 2.0) * 0.90, 0.0, 1.0)


## ── 表情：不是任何时候都要笑 ──
## 嘴角 corner_dy: 正值=上扬(笑)，负值=下垂(难过/紧绷)
## brow_in / brow_out: 眉毛内端/外端的高度偏移（内高=难过，内低=凌厉）
## eye: 眼睛开合乘数
const EXPRESSIONS := {
	"neutral": {"label": "平静", "corner_dy": 0.0000, "mouth_w": 1.00,
		"brow_in": 0.0000, "brow_out": 0.0000, "eye": 1.00},
	"serious": {"label": "严肃", "corner_dy": -0.0022, "mouth_w": 1.08,
		"brow_in": -0.0034, "brow_out": 0.0006, "eye": 0.92},
	"tired": {"label": "疲惫", "corner_dy": -0.0034, "mouth_w": 0.96,
		"brow_in": 0.0018, "brow_out": -0.0044, "eye": 0.82},
	"sad": {"label": "低落", "corner_dy": -0.0062, "mouth_w": 0.90,
		"brow_in": 0.0050, "brow_out": -0.0022, "eye": 0.94},
	"stern": {"label": "凌厉", "corner_dy": -0.0040, "mouth_w": 1.04,
		"brow_in": -0.0060, "brow_out": 0.0026, "eye": 0.84},
	"gentle": {"label": "温和", "corner_dy": 0.0052, "mouth_w": 1.04,
		"brow_in": 0.0014, "brow_out": 0.0010, "eye": 1.05},
}

## 权重：多数是平静/严肃/疲惫，只有少数在笑，避免"人人都在笑"
const EXPR_WEIGHTS := [
	["neutral", 30], ["serious", 20], ["tired", 17], ["sad", 11],
	["stern", 11], ["gentle", 11],
]

static func expression_for(avatar: Dictionary) -> Dictionary:
	var explicit := str(avatar.get("expression", ""))
	if explicit != "" and EXPRESSIONS.has(explicit):
		return {"id": explicit, "params": EXPRESSIONS[explicit]}
	var total := 0
	for row in EXPR_WEIGHTS:
		total += int((row as Array)[1])
	var key := str(avatar.get("id", "")) + str(avatar.get("sex", "")) + "expr"
	var pick := absi(key.hash()) % total
	var acc := 0
	var chosen := "neutral"
	for row in EXPR_WEIGHTS:
		acc += int((row as Array)[1])
		if pick < acc:
			chosen = str((row as Array)[0])
			break
	return {"id": chosen, "params": EXPRESSIONS[chosen]}


static func aesthetic_params(avatar: Dictionary) -> Dictionary:
	var key := str(avatar.get("id", "")) + str(avatar.get("sex", "")) + "beauty"
	var h := absi(key.hash())
	# 用不同位段取不同维度，避免各维度完全相关
	var symmetry := 0.86 + float(h % 15) * 0.01           # 0.86~1.00
	var feature := 0.88 + float((h / 15) % 25) * 0.01     # 0.88~1.12
	# 光滑度整体上调：干净的脸才是默认，粗糙是例外。
	var smooth := 0.58 + float((h / 375) % 100) / 100.0 * 0.42   # 0.58~1.0
	# 年龄（越大越年轻）：默认偏年轻，只有少数偏老
	var age := age_for(avatar)
	var youth := 1.0 - age
	var sharp := float((h / 37500) % 100) / 100.0
	var lash := 0.4 + float((h / 3750000) % 60) / 100.0   # 0.4~1.0
	# 年龄/病痛会压低光滑度（沧桑感）
	var fatigue := clampf(float(avatar.get("fatigue", 0)) / 100.0, 0.0, 1.0)
	smooth = clampf(smooth - fatigue * 0.35, 0.0, 1.0)
	return {"symmetry": symmetry, "feature": feature, "smooth": smooth,
		"sharp": sharp, "lash": lash, "youth": youth, "age": age}

## 眉型几何：把 tilt/arch 放大到可见，并按样式给额外结构
## 返回 [{dx, dy, sx, sy}]（相对眼中心，sd 由调用方乘）
static func brow_segments(style_id: String, brow_t: float) -> Array:
	match style_id:
		"angled":
			# 剑眉：内侧低、外侧高，外端收尖（两段）
			return [{"dx": 0.018, "dy": -0.004, "sx": 0.030, "sy": brow_t + 0.008},
				{"dx": 0.046, "dy": 0.009, "sx": 0.026, "sy": brow_t + 0.002}]
		"arched":
			# 拱眉：三段，中间抬最高
			return [{"dx": 0.012, "dy": 0.000, "sx": 0.024, "sy": brow_t + 0.004},
				{"dx": 0.032, "dy": 0.011, "sx": 0.024, "sy": brow_t + 0.006},
				{"dx": 0.052, "dy": 0.002, "sx": 0.020, "sy": brow_t}]
		"worried":
			# 八字眉：内侧高、外侧低
			return [{"dx": 0.014, "dy": 0.010, "sx": 0.026, "sy": brow_t + 0.004},
				{"dx": 0.042, "dy": -0.008, "sx": 0.026, "sy": brow_t}]
		"bushy":
			# 粗眉：上下两层叠出厚度
			return [{"dx": 0.032, "dy": 0.002, "sx": 0.056, "sy": brow_t + 0.012},
				{"dx": 0.032, "dy": 0.014, "sx": 0.048, "sy": brow_t * 0.7}]
		"high":
			# 高挑眉：整体抬高 + 外端上扬
			return [{"dx": 0.030, "dy": 0.016, "sx": 0.048, "sy": brow_t},
				{"dx": 0.056, "dy": 0.022, "sx": 0.018, "sy": brow_t * 0.8}]
		"thin":
			return [{"dx": 0.032, "dy": 0.002, "sx": 0.052, "sy": maxf(0.006, brow_t - 0.006)}]
		"thick":
			return [{"dx": 0.032, "dy": 0.000, "sx": 0.058, "sy": brow_t + 0.010}]
		_:
			return [{"dx": 0.032, "dy": 0.000, "sx": 0.056, "sy": brow_t}]

## ── 鼻子：4 种鼻型 × 6 段解剖结构 ──
## 部件：root 鼻根 / bridge 鼻背 / tip 鼻尖 / ala 鼻翼(左右) / columella 鼻小柱 /
##       nostril 鼻孔(左右)。每种鼻型给出各自的比例，别人一眼能分出是不同鼻子。
## 参数含义（相对于鼻长的比例）：
##   root_w 鼻根宽 / bridge_w 鼻背宽 / tip_w 鼻尖宽 / ala_w 鼻翼外张
##   tip_rise 鼻尖前突 / tip_drop 鼻尖下垂 / bridge_h 鼻背高度
const NOSE_TYPES := {
	"straight": {"label": "直鼻", "root_w": 0.32, "bridge_w": 0.34, "tip_w": 0.46,
		"ala_w": 0.52, "tip_rise": 0.026, "tip_drop": 0.0, "bridge_h": 0.024},
	"upturned": {"label": "上翘鼻", "root_w": 0.30, "bridge_w": 0.32, "tip_w": 0.50,
		"ala_w": 0.56, "tip_rise": 0.034, "tip_drop": -0.008, "bridge_h": 0.020},
	"aquiline": {"label": "鹰钩鼻", "root_w": 0.28, "bridge_w": 0.38, "tip_w": 0.42,
		"ala_w": 0.44, "tip_rise": 0.036, "tip_drop": 0.010, "bridge_h": 0.030},
	"wide": {"label": "宽鼻", "root_w": 0.38, "bridge_w": 0.46, "tip_w": 0.58,
		"ala_w": 0.70, "tip_rise": 0.022, "tip_drop": 0.0, "bridge_h": 0.020},
}

## 按 avatar 确定性取鼻型（同人稳定）
static func nose_type_for(avatar: Dictionary) -> Dictionary:
	var explicit := str(avatar.get("nose_type", ""))
	var ids: Array = NOSE_TYPES.keys()
	ids.sort()
	var key := str(avatar.get("id", "")) + str(avatar.get("sex", "")) + "nose"
	var id := str(ids[absi(key.hash()) % ids.size()])
	if explicit != "" and NOSE_TYPES.has(explicit):
		id = explicit
	return {"id": id, "params": NOSE_TYPES[id]}

## 生成鼻子的六个部件。
## nose_h 鼻长、feat_z 面部前平面、eye_y 眼线高度、nw 鼻子整体宽度乘数。
## 返回 [{dx, dy, dz, sx, sy, sz, token}]，token: skin / skin_hi / skin_dark / shadow
static func nose_parts(nose_id: String, nose_h: float, nw: float) -> Array:
	var t: Dictionary = NOSE_TYPES.get(nose_id, NOSE_TYPES["straight"])
	var out: Array = []
	# 尺寸以 17.6cm 头宽为基准。旧实现鼻根/鼻背宽达 6–7cm，接近半张脸，
	# 是鼻子始终像方块的根因。这里重标定为 1.5–5.5cm 的真实可读范围。
	var root_w := 0.013 * float(t.root_w) / 0.32 * nw
	var bridge_w := 0.013 * float(t.bridge_w) / 0.34 * nw
	var tip_w := 0.020 * float(t.tip_w) / 0.46 * nw
	var ala_w := 0.008 * float(t.ala_w) / 0.52 * nw
	var rise := float(t.tip_rise) * 0.28
	var drop := float(t.tip_drop) * 0.70
	var bh := float(t.bridge_h) * 0.40

	# ① 鼻根：最窄，贴近眉心下方；分成上/下两片形成渐变宽度。
	out.append({"part": "root", "dy": -nose_h * 0.10, "dz": 0.002,
		"sx": root_w * 0.86, "sy": nose_h * 0.18, "sz": maxf(0.008, bh * 0.60),
		"token": "skin"})
	out.append({"part": "root", "dy": -nose_h * 0.22, "dz": bh * 0.20,
		"sx": root_w, "sy": nose_h * 0.18, "sz": maxf(0.009, bh * 0.72),
		"token": "skin"})
	# ② 鼻背：上窄下宽两段，避免一根等宽方柱。
	out.append({"part": "bridge", "dy": -nose_h * 0.38, "dz": bh * 0.44,
		"sx": bridge_w * 0.88, "sy": nose_h * 0.25, "sz": maxf(0.010, bh * 0.80),
		"token": "skin_hi"})
	out.append({"part": "bridge", "dy": -nose_h * 0.56, "dz": bh * 0.58,
		"sx": bridge_w * 1.06, "sy": nose_h * 0.22, "sz": maxf(0.011, bh),
		"token": "skin_hi"})
	# ③ 鼻尖：两层交叠，前层更小，体素化后读作圆润鼻球而不是单方块。
	out.append({"part": "tip", "dy": -nose_h * 0.75 - drop, "dz": bh * 0.50 + rise,
		"sx": tip_w, "sy": nose_h * 0.18, "sz": maxf(0.010, bh * 0.82),
		"token": "skin_hi"})
	out.append({"part": "tip", "dy": -nose_h * 0.78 - drop, "dz": bh * 0.72 + rise,
		"sx": tip_w * 0.68, "sy": nose_h * 0.12, "sz": maxf(0.007, bh * 0.58),
		"token": "skin_hi"})
	# ④ 鼻翼：左右各一；总鼻翼宽约 3.6–5.5cm。
	for sd in [-1.0, 1.0]:
		out.append({"part": "ala", "dx": float(sd) * (tip_w * 0.32 + ala_w * 0.42),
			"dy": -nose_h * 0.78 - drop, "dz": bh * 0.25 + rise * 0.52,
			"sx": ala_w, "sy": nose_h * 0.18, "sz": maxf(0.010, bh * 0.72),
			"token": "skin"})
	# ⑤ 鼻小柱：两鼻孔之间的细竖条。
	out.append({"part": "columella", "dy": -nose_h * 0.91 - drop,
		"dz": bh * 0.34 + rise * 0.68, "sx": maxf(0.006, ala_w * 0.38),
		"sy": nose_h * 0.13, "sz": maxf(0.007, bh * 0.48), "token": "skin"})
	# ⑥ 鼻孔：小而内收，避免变成两个黑色方洞。
	for sd in [-1.0, 1.0]:
		out.append({"part": "nostril", "dx": float(sd) * (tip_w * 0.25 + ala_w * 0.26),
			"dy": -nose_h * 0.86 - drop, "dz": bh * 0.22 + rise * 0.42,
			"sx": maxf(0.005, ala_w * 0.34), "sy": maxf(0.004, nose_h * 0.055),
			"sz": maxf(0.005, bh * 0.28), "token": "shadow"})
	# 鼻侧阴影：两条极细暗线，让鼻背从脸面中分离。
	for sd in [-1.0, 1.0]:
		out.append({"part": "side_shadow",
			"dx": float(sd) * (bridge_w * 0.55 + 0.003), "dy": -nose_h * 0.43,
			"dz": bh * 0.20, "sx": 0.0045, "sy": nose_h * 0.42,
			"sz": maxf(0.005, bh * 0.32), "token": "shadow"})
	return out

## ── 女性脸部精修参数（男性同样可用，只是权重不同）──
## lower_taper 下半脸收窄、brow_drop 眉眼下移、lip_refine 唇形精修、
## jaw_curve 连续下颌线、mass 整体量感
static func face_refine_for(sex: String) -> Dictionary:
	if sex == "female":
		return {"lower_taper": 0.80, "brow_drop": 0.011, "lip_refine": 1.0,
			"jaw_curve": 1.0, "mass": 0.93, "cheek_shadow": 1.0}
	elif sex == "male":
		return {"lower_taper": 0.96, "brow_drop": 0.003, "lip_refine": 0.35,
			"jaw_curve": 0.6, "mass": 1.03, "cheek_shadow": 0.5}
	return {"lower_taper": 0.93, "brow_drop": 0.007, "lip_refine": 0.7,
		"jaw_curve": 0.85, "mass": 1.0, "cheek_shadow": 0.8}
