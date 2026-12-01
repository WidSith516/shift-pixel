extends RefCounted
## 参数化体素资产库。
##
## 设计依据（用户已确认）：
##  - 家具六类参数化拼装：床 / 桌 / 架 / 柜 / 台 / 凳
##  - 每件 30+ 块，带磨损痕迹
##  - 建筑构件：门窗 / 楼梯 / 灯具 / 管道 / 通风
##  - 生活杂物 = 资源点的视觉载体（水桶=水，箱=食材/零件，杯=水，纸堆=记录，工具箱=工具）
##
## 每个资产返回 Array[Dictionary]，每项：
##   center: Vector3（相对资产原点，原点在地面中心）
##   size:   Vector3
##   family: 材质族（wood/metal/cloth/paper/plastic/concrete/glass/lamp）
##   wear:   0–1 磨损强度（决定颜色偏移与粗糙度）
##   jitter: 0–1 明暗抖动
##
## 材质族映射到 art/materials 下已有的 24 张程序化 PBR 图，不新造贴图。

## 资产尺寸单位：米。所有资产以地面中心为原点。

const FAMILY_TEXTURE := {
	"wood": "linoleum",
	"metal": "steel",
	"painted": "painted_steel",
	"cloth": "cloth",
	"paper": "paper",
	"plastic": "rubber",
	"concrete": "concrete",
	"plaster": "plaster",
}

const FAMILY_TINT := {
	"wood": Color("8a7355"),
	"metal": Color("9aa8ab"),
	"painted": Color("7f958e"),
	"cloth": Color("8f9a86"),
	"paper": Color("c2c0ac"),
	"plastic": Color("78858a"),
	"concrete": Color("a7aaa4"),
	"plaster": Color("a9b4ac"),
}

## ─────────── 六类家具 ───────────

## 床：4 腿 + 双侧栏 6 + 床头 4 + 床尾 3 + 床垫 3 + 枕 2 + 毯 6 + 床下箱 2 + 接缝 2 = 32 块
static func bed(length: float = 2.0, width: float = 1.0, seed_value: int = 0, wear: float = 0.4) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var leg_h := 0.28
	var frame_h := 0.12
	var mattress_h := 0.18
	var l := length * 0.5
	var w := width * 0.5
	# 4 腿
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(_part(Vector3(sx * (l - 0.09), leg_h * 0.5, sz * (w - 0.09)),
				Vector3(0.07, leg_h, 0.07), "wood", wear + rng.randf_range(0.0, 0.2)))
	# 床架：两侧各 3 段
	for sz in [-1.0, 1.0]:
		for seg in range(3):
			var cx := -l + 0.10 + (2.0 * l - 0.20) * (float(seg) + 0.5) / 3.0
			out.append(_part(Vector3(cx, leg_h + frame_h * 0.5, sz * (w - 0.05)),
				Vector3((2.0 * l - 0.24) / 3.0, frame_h, 0.06), "wood", wear))
	# 床头：3 竖档 + 1 横档
	for i in range(3):
		var cz := -w + 0.12 + (2.0 * w - 0.24) * (float(i) + 0.5) / 3.0
		out.append(_part(Vector3(-l + 0.05, leg_h + frame_h + 0.26, cz),
			Vector3(0.05, 0.52, 0.05), "wood", wear + 0.1))
	out.append(_part(Vector3(-l + 0.05, leg_h + frame_h + 0.54, 0.0),
		Vector3(0.05, 0.07, 2.0 * w - 0.18), "wood", wear + 0.15))
	# 床尾：2 竖档 + 1 横档
	for i in range(2):
		var cz2 := -w + 0.20 + (2.0 * w - 0.40) * (float(i) + 0.5) / 2.0
		out.append(_part(Vector3(l - 0.05, leg_h + frame_h + 0.14, cz2),
			Vector3(0.05, 0.28, 0.05), "wood", wear))
	out.append(_part(Vector3(l - 0.05, leg_h + frame_h + 0.30, 0.0),
		Vector3(0.05, 0.06, 2.0 * w - 0.30), "wood", wear))
	# 床垫 3 段
	for seg in range(3):
		var cx2 := -l + 0.10 + (2.0 * l - 0.20) * (float(seg) + 0.5) / 3.0
		out.append(_part(Vector3(cx2, leg_h + frame_h + mattress_h * 0.5, 0.0),
			Vector3((2.0 * l - 0.20) / 3.0 - 0.01, mattress_h, 2.0 * w - 0.10), "cloth",
			wear + rng.randf_range(0.0, 0.15)))
	# 枕 2
	for i in range(2):
		out.append(_part(Vector3(-l + 0.28, leg_h + frame_h + mattress_h + 0.05,
			(-w + 0.10) + (2.0 * w - 0.20) * (float(i) + 0.5) / 2.0),
			Vector3(0.34, 0.10, (2.0 * w - 0.20) / 2.0 - 0.04), "cloth", wear + 0.2))
	# 毯：6 段，靠近床尾那几段更皱
	for seg in range(6):
		var t := float(seg) / 5.0
		var cx3 := -l + 0.55 + (2.0 * l - 0.70) * t
		var lift := 0.02 + sin(t * 3.1) * 0.012 + rng.randf_range(0.0, 0.008)
		out.append(_part(Vector3(cx3, leg_h + frame_h + mattress_h + 0.01 + lift, 0.0),
			Vector3((2.0 * l - 0.70) / 6.0, 0.035 + lift, 2.0 * w - 0.02), "cloth",
			wear + 0.25 + t * 0.2))
	# 床下箱 2
	for i in range(2):
		out.append(_part(Vector3(-l + 0.35 + float(i) * 0.55, 0.14, 0.0),
			Vector3(0.42, 0.22, 2.0 * w - 0.30), "plastic", wear + 0.3))
	# 床垫接缝 2
	for i in range(2):
		out.append(_part(Vector3(-l + 0.10 + (2.0 * l - 0.20) * (0.33 + 0.34 * float(i)),
			leg_h + frame_h + mattress_h * 0.55, 0.0),
			Vector3(0.015, mattress_h * 0.9, 2.0 * w - 0.12), "cloth", wear + 0.35))
	return out

## 桌：4 腿 + 桌面板 6 + 边框 4 + 抽屉 5 + 抽屉面 3 + 横撑 2 + 桌下杂物 3 = 27，加桌面划痕 4 = 31
static func desk(length: float = 1.2, width: float = 0.6, height: float = 0.75,
		seed_value: int = 0, wear: float = 0.35) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var l := length * 0.5
	var w := width * 0.5
	var top_t := 0.05
	# 4 腿
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(_part(Vector3(sx * (l - 0.06), (height - top_t) * 0.5, sz * (w - 0.06)),
				Vector3(0.05, height - top_t, 0.05), "metal", wear + 0.1))
	# 桌面 6 段
	for i in range(3):
		for j in range(2):
			out.append(_part(
				Vector3(-l + 2.0 * l * (float(i) + 0.5) / 3.0, height - top_t * 0.5,
					-w + 2.0 * w * (float(j) + 0.5) / 2.0),
				Vector3(2.0 * l / 3.0 - 0.006, top_t, w - 0.006), "wood", wear))
	# 边框 4
	for sz in [-1.0, 1.0]:
		out.append(_part(Vector3(0.0, height - top_t - 0.02, sz * (w - 0.015)),
			Vector3(2.0 * l, 0.04, 0.03), "wood", wear + 0.05))
	for sx in [-1.0, 1.0]:
		out.append(_part(Vector3(sx * (l - 0.015), height - top_t - 0.02, 0.0),
			Vector3(0.03, 0.04, 2.0 * w), "wood", wear + 0.05))
	# 抽屉 5
	for i in range(5):
		out.append(_part(Vector3(l * 0.35, height - 0.16 - float(floori(i / 2.0)) * 0.14,
			-w + 0.02 + float(i % 2) * 0.02),
			Vector3(0.42, 0.11, 0.02), "metal", wear + 0.2))
	# 抽屉面 3
	for i in range(3):
		out.append(_part(Vector3(l * 0.35 + (float(i) - 1.0) * 0.14, height - 0.16, -w + 0.035),
			Vector3(0.10, 0.02, 0.015), "metal", wear + 0.3))
	# 横撑 2
	for sz in [-1.0, 1.0]:
		out.append(_part(Vector3(0.0, 0.14, sz * (w - 0.06)),
			Vector3(2.0 * l - 0.16, 0.03, 0.03), "metal", wear + 0.25))
	# 桌下杂物 3
	for i in range(3):
		out.append(_part(Vector3(-l * 0.45 + rng.randf_range(-0.1, 0.1), 0.06,
			rng.randf_range(-w * 0.5, w * 0.5)),
			Vector3(0.18, 0.12, 0.14), "paper", wear + 0.4))
	# 桌面划痕 4（很薄的深色片）
	for i in range(4):
		out.append(_part(Vector3(rng.randf_range(-l * 0.7, l * 0.7), height + 0.002,
			rng.randf_range(-w * 0.7, w * 0.7)),
			Vector3(rng.randf_range(0.08, 0.22), 0.004, 0.012), "wood", wear + 0.6))
	return out

## 架：立柱 4 + 层板 5×3 + 背板 4 + 侧板 4 + 架上物品 8 = 35
static func shelf(width: float = 1.0, depth: float = 0.35, height: float = 1.8,
		seed_value: int = 0, wear: float = 0.3) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var w := width * 0.5
	var d := depth * 0.5
	# 4 立柱
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(_part(Vector3(sx * (w - 0.03), height * 0.5, sz * (d - 0.02)),
				Vector3(0.05, height, 0.04), "metal", wear + 0.1))
	# 5 层板，每层 3 段
	for level in range(5):
		var y := 0.10 + float(level) * (height - 0.16) / 4.0
		for seg in range(3):
			out.append(_part(Vector3(-w + 2.0 * w * (float(seg) + 0.5) / 3.0, y,
				-by_zero()),
				Vector3(2.0 * w / 3.0 - 0.008, 0.028, 2.0 * d - 0.04), "wood", wear))
	# 背板 4（顶边不超过 height）
	var back_h: float = (height - 0.30) / 4.0
	for i in range(4):
		var cy: float = 0.20 + back_h * (float(i) + 0.5)
		out.append(_part(Vector3(0.0, cy, -d + 0.01),
			Vector3(2.0 * w - 0.10, back_h * 0.92, 0.012), "wood", wear + 0.15))
	# 侧板 4（顶边不超过 height）
	for sx in [-1.0, 1.0]:
		for i in range(2):
			var sy: float = 0.30 + height * 0.42 * float(i) * 0.55
			out.append(_part(Vector3(sx * (w - 0.008), sy, 0.0),
				Vector3(0.012, height * 0.34, 2.0 * d - 0.05), "wood", wear + 0.15))
	# 架上物品 8
	for i in range(8):
		var level2 := rng.randi_range(0, 3)
		var y2 := 0.16 + float(level2) * (height - 0.16) / 4.0
		out.append(_part(Vector3(rng.randf_range(-w + 0.12, w - 0.12), y2 + 0.075,
			rng.randf_range(-d + 0.08, d - 0.06)),
			Vector3(rng.randf_range(0.10, 0.20), rng.randf_range(0.10, 0.16), 0.09),
			"paper" if rng.randf() < 0.6 else "plastic", wear + 0.35))
	return out

static func by_zero() -> float:
	return 0.0

## 柜台：台体 6 + 台面 4 + 前板 3 + 踢脚 2 + 抽屉 4 + 台面器物 6 + 磨损 3 = 28，加细节 4 = 32
static func counter(length: float = 1.6, depth: float = 0.6, height: float = 0.95,
		seed_value: int = 0, wear: float = 0.45) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var l := length * 0.5
	var w := depth * 0.5
	# 台体 6（2×3）
	for i in range(3):
		for j in range(2):
			out.append(_part(
				Vector3(-l + 2.0 * l * (float(i) + 0.5) / 3.0, (height - 0.04) * 0.5,
					-w + 2.0 * w * (float(j) + 0.5) / 2.0),
				Vector3(2.0 * l / 3.0 - 0.01, height - 0.04, w - 0.01), "painted", wear))
	# 台面 4
	for i in range(2):
		for j in range(2):
			out.append(_part(
				Vector3(-l + 2.0 * l * (float(i) + 0.5) / 2.0, height - 0.02,
					-w + 2.0 * w * (float(j) + 0.5) / 2.0),
				Vector3(l - 0.006, 0.04, w - 0.006), "metal", wear + 0.1))
	# 前板 3
	for i in range(3):
		out.append(_part(Vector3(-l + 2.0 * l * (float(i) + 0.5) / 3.0, height * 0.45, w - 0.012),
			Vector3(2.0 * l / 3.0 - 0.02, height * 0.75, 0.02), "painted", wear + 0.2))
	# 踢脚 2
	for i in range(2):
		out.append(_part(Vector3(-l + 2.0 * l * (float(i) + 0.5) / 2.0, 0.04, 0.0),
			Vector3(l - 0.02, 0.08, 2.0 * w - 0.06), "metal", wear + 0.4))
	# 抽屉 4
	for i in range(4):
		out.append(_part(Vector3(-l * 0.5 + float(i % 2) * 0.30, height * 0.62,
			w + 0.005),
			Vector3(0.26, 0.12, 0.012), "metal", wear + 0.25))
	# 台面器物 8
	for i in range(8):
		out.append(_part(Vector3(rng.randf_range(-l + 0.15, l - 0.15), height + 0.035,
			rng.randf_range(-w + 0.10, w - 0.10)),
			Vector3(rng.randf_range(0.08, 0.16), 0.06, 0.08),
			"plastic" if rng.randf() < 0.5 else "paper", wear + 0.3))
	# 磨损 3
	for i in range(3):
		out.append(_part(Vector3(rng.randf_range(-l * 0.8, l * 0.8), height + 0.001,
			rng.randf_range(-w * 0.6, w * 0.6)),
			Vector3(rng.randf_range(0.10, 0.28), 0.003, 0.015), "painted", wear + 0.7))
	return out

## 柜：柜体 6 + 门 4 + 把手 4 + 顶板 2 + 底座 2 + 层板 3 + 锁 2 + 标签 2 = 25，加细节 6 = 31
static func storage(width: float = 0.9, depth: float = 0.5, height: float = 1.6,
		seed_value: int = 0, wear: float = 0.4) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var w := width * 0.5
	var d := depth * 0.5
	# 柜体 6
	for i in range(3):
		for j in range(2):
			out.append(_part(
				Vector3(-w + 2.0 * w * (float(i) + 0.5) / 3.0, height * 0.5,
					-d + 2.0 * d * (float(j) + 0.5) / 2.0),
				Vector3(2.0 * w / 3.0 - 0.012, height, d - 0.012), "metal", wear))
	# 门 4（双开，每扇 2 段）
	for side in [-1.0, 1.0]:
		for i in range(2):
			out.append(_part(Vector3(side * w * 0.5, height * (0.35 + 0.30 * float(i)), d - 0.008),
				Vector3(w - 0.02, height * 0.28, 0.016), "painted", wear + 0.15))
	# 把手 4
	for side in [-1.0, 1.0]:
		for i in range(2):
			out.append(_part(Vector3(side * 0.04, height * (0.35 + 0.30 * float(i)), d + 0.02),
				Vector3(0.03, 0.10, 0.03), "metal", wear + 0.3))
	# 顶板 2
	for i in range(2):
		out.append(_part(Vector3(-w + 2.0 * w * (float(i) + 0.5) / 2.0, height + 0.015, 0.0),
			Vector3(w - 0.005, 0.03, 2.0 * d), "metal", wear + 0.2))
	# 底座 2
	for i in range(2):
		out.append(_part(Vector3(-w + 2.0 * w * (float(i) + 0.5) / 2.0, 0.03, 0.0),
			Vector3(w - 0.02, 0.06, 2.0 * d - 0.04), "metal", wear + 0.5))
	# 层板 3
	for i in range(3):
		out.append(_part(Vector3(0.0, height * (0.25 + 0.25 * float(i)), 0.0),
			Vector3(2.0 * w - 0.04, 0.02, 2.0 * d - 0.06), "metal", wear + 0.2))
	# 锁 2
	for i in range(2):
		out.append(_part(Vector3(0.0, height * (0.45 + 0.30 * float(i)), d + 0.025),
			Vector3(0.05, 0.06, 0.02), "metal", wear + 0.1))
	# 标签 2
	for i in range(2):
		out.append(_part(Vector3(rng.randf_range(-w * 0.6, w * 0.6), height * 0.86, d + 0.012),
			Vector3(0.10, 0.06, 0.004), "paper", wear + 0.4))
	# 细节 6：门缝
	for i in range(6):
		out.append(_part(Vector3(rng.randf_range(-w * 0.8, w * 0.8), height * rng.randf_range(0.2, 0.8),
			d + 0.002), Vector3(0.006, 0.10, 0.004), "metal", wear + 0.6))
	return out

## 凳：座面 4 + 4 腿 + 横撑 4 + 座面拼接 3 + 磨损 4 + 脚垫 4 = 23，加铆钉 8 = 31
static func bench(length: float = 1.2, width: float = 0.35, height: float = 0.45,
		seed_value: int = 0, wear: float = 0.5) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var l := length * 0.5
	var w := width * 0.5
	# 座面 4
	for i in range(2):
		for j in range(2):
			out.append(_part(
				Vector3(-l + 2.0 * l * (float(i) + 0.5) / 2.0, height - 0.03,
					-w + 2.0 * w * (float(j) + 0.5) / 2.0),
				Vector3(l - 0.008, 0.06, w - 0.008), "wood", wear))
	# 4 腿
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(_part(Vector3(sx * (l - 0.08), (height - 0.06) * 0.5, sz * (w - 0.06)),
				Vector3(0.055, height - 0.06, 0.055), "metal", wear + 0.15))
	# 横撑 4
	for sz in [-1.0, 1.0]:
		out.append(_part(Vector3(0.0, 0.16, sz * (w - 0.06)),
			Vector3(2.0 * l - 0.18, 0.03, 0.03), "metal", wear + 0.3))
	for sx in [-1.0, 1.0]:
		out.append(_part(Vector3(sx * (l - 0.08), 0.16, 0.0),
			Vector3(0.03, 0.03, 2.0 * w - 0.14), "metal", wear + 0.3))
	# 座面拼接 3
	for i in range(3):
		out.append(_part(Vector3(-l + 2.0 * l * (float(i) + 0.5) / 3.0, height - 0.058, 0.0),
			Vector3(0.008, 0.01, 2.0 * w - 0.02), "wood", wear + 0.55))
	# 磨损 4
	for i in range(4):
		out.append(_part(Vector3(rng.randf_range(-l * 0.8, l * 0.8), height + 0.001,
			rng.randf_range(-w * 0.7, w * 0.7)),
			Vector3(rng.randf_range(0.06, 0.18), 0.003, 0.012), "wood", wear + 0.75))
	# 脚垫 4
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(_part(Vector3(sx * (l - 0.08), 0.015, sz * (w - 0.06)),
				Vector3(0.07, 0.03, 0.07), "plastic", wear + 0.4))
	# 铆钉 8
	for i in range(8):
		out.append(_part(Vector3(rng.randf_range(-l + 0.1, l - 0.1), height - 0.005,
			rng.randf_range(-w + 0.04, w - 0.04)),
			Vector3(0.018, 0.008, 0.018), "metal", wear + 0.2))
	return out

## 小桌（餐桌/茶几）：桌面 4 + 4 腿 + 撑 2 + 桌面物 6 + 磨损 3 = 19，加拼接 4 + 脚垫 4 = 27，加钉 4 = 31
static func table(length: float = 0.9, width: float = 0.9, height: float = 0.72,
		seed_value: int = 0, wear: float = 0.4) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var l := length * 0.5
	var w := width * 0.5
	# 桌面 4
	for i in range(2):
		for j in range(2):
			out.append(_part(
				Vector3(-l + 2.0 * l * (float(i) + 0.5) / 2.0, height - 0.025,
					-w + 2.0 * w * (float(j) + 0.5) / 2.0),
				Vector3(l - 0.006, 0.05, w - 0.006), "wood", wear))
	# 4 腿
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(_part(Vector3(sx * (l - 0.07), (height - 0.05) * 0.5, sz * (w - 0.07)),
				Vector3(0.05, height - 0.05, 0.05), "wood", wear + 0.1))
	# 撑 2
	for sz in [-1.0, 1.0]:
		out.append(_part(Vector3(0.0, 0.18, sz * (w - 0.07)),
			Vector3(2.0 * l - 0.16, 0.03, 0.03), "wood", wear + 0.25))
	# 桌面物 6
	for i in range(6):
		out.append(_part(Vector3(rng.randf_range(-l + 0.14, l - 0.14), height + 0.05,
			rng.randf_range(-w + 0.12, w - 0.12)),
			Vector3(rng.randf_range(0.06, 0.13), rng.randf_range(0.06, 0.11), 0.07),
			"paper" if rng.randf() < 0.5 else "plastic", wear + 0.3))
	# 磨损 3
	for i in range(3):
		out.append(_part(Vector3(rng.randf_range(-l * 0.8, l * 0.8), height + 0.001,
			rng.randf_range(-w * 0.8, w * 0.8)),
			Vector3(rng.randf_range(0.06, 0.16), 0.003, 0.01), "wood", wear + 0.7))
	# 拼接 4
	for i in range(4):
		out.append(_part(Vector3(-l + 2.0 * l * (float(i % 2) + 0.5) / 2.0, height - 0.052,
			-w * 0.5 + float(floori(i / 2.0)) * w), Vector3(l - 0.01, 0.008, 0.008), "wood", wear + 0.5))
	# 脚垫 4
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(_part(Vector3(sx * (l - 0.07), 0.015, sz * (w - 0.07)),
				Vector3(0.06, 0.03, 0.06), "plastic", wear + 0.35))
	# 钉 4
	for i in range(4):
		out.append(_part(Vector3(rng.randf_range(-l + 0.1, l - 0.1), height - 0.004,
			rng.randf_range(-w + 0.08, w - 0.08)),
			Vector3(0.015, 0.006, 0.015), "metal", wear + 0.2))
	return out

static func _part(center: Vector3, size: Vector3, family: String, wear: float) -> Dictionary:
	return {
		"center": center,
		"size": size,
		"family": family,
		"wear": clampf(wear, 0.0, 1.0),
	}

## ─────────── 建筑构件 ───────────

## 门框：两侧立柱各 3 段 + 上楣 3 段 + 门槛 + 铰链 2 + 把手 + 门牌 = 16
static func door_frame(width: float = 1.0, height: float = 2.1, thick: float = 0.12,
		seed_value: int = 0, wear: float = 0.45) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var w := width * 0.5
	# 两侧立柱各 3 段
	for sx in [-1.0, 1.0]:
		for i in range(3):
			out.append(_part(Vector3(sx * (w + thick * 0.5), height * (float(i) + 0.5) / 3.0, 0.0),
				Vector3(thick, height / 3.0, thick * 1.4), "painted", wear))
	# 上楣 3 段
	for i in range(3):
		out.append(_part(Vector3(-w + 2.0 * w * (float(i) + 0.5) / 3.0, height + thick * 0.5, 0.0),
			Vector3(2.0 * w / 3.0, thick, thick * 1.4), "painted", wear + 0.1))
	# 门槛
	out.append(_part(Vector3(0.0, 0.02, 0.0), Vector3(2.0 * w + thick * 2.0, 0.04, thick * 1.5),
		"metal", wear + 0.5))
	# 铰链 2
	for i in range(2):
		out.append(_part(Vector3(-w - thick * 0.2, height * (0.3 + 0.4 * float(i)), thick * 0.7),
			Vector3(0.05, 0.10, 0.03), "metal", wear + 0.2))
	# 把手
	out.append(_part(Vector3(w - 0.08, height * 0.45, thick * 0.75),
		Vector3(0.04, 0.16, 0.04), "metal", wear + 0.15))
	# 门牌
	out.append(_part(Vector3(0.0, height * 0.78, thick * 0.72),
		Vector3(0.22, 0.10, 0.012), "paper", wear + 0.3))
	return out

## 窗：框 4 + 竖梃 2 + 横档 2 + 玻璃 4 + 窗台 + 把手 = 14
static func window_frame(width: float = 1.4, height: float = 1.2, thick: float = 0.10,
		seed_value: int = 0, wear: float = 0.4) -> Array:
	var w := width * 0.5
	var h := height * 0.5
	var out: Array = []
	# 上下框
	for sy in [-1.0, 1.0]:
		out.append(_part(Vector3(0.0, sy * h, 0.0), Vector3(width, thick, thick * 1.2),
			"metal", wear))
	# 左右框
	for sx in [-1.0, 1.0]:
		out.append(_part(Vector3(sx * w, 0.0, 0.0), Vector3(thick, height, thick * 1.2),
			"metal", wear))
	# 竖梃 2
	for i in range(2):
		out.append(_part(Vector3(-w + width * (float(i) + 1.0) / 3.0, 0.0, 0.0),
			Vector3(thick * 0.6, height, thick * 0.8), "metal", wear + 0.1))
	# 横档 2
	for i in range(2):
		out.append(_part(Vector3(0.0, -h + height * (float(i) + 1.0) / 3.0, 0.0),
			Vector3(width, thick * 0.6, thick * 0.8), "metal", wear + 0.1))
	# 玻璃 4
	for i in range(2):
		for j in range(2):
			out.append(_part(Vector3(-w + width * (float(i) + 0.5) / 2.0,
				-h + height * (float(j) + 0.5) / 2.0, 0.0),
				Vector3(width / 2.0 - thick, height / 2.0 - thick, 0.012), "paper", 0.05))
	# 窗台
	out.append(_part(Vector3(0.0, -h - thick * 0.6, thick * 0.4),
		Vector3(width + thick * 2.0, thick, thick * 2.2), "metal", wear + 0.2))
	# 把手
	out.append(_part(Vector3(w - 0.08, 0.0, thick * 1.1), Vector3(0.03, 0.10, 0.03),
		"metal", wear + 0.15))
	return out

## 楼梯段：踏步 8 + 侧板 2 + 扶手立柱 4 + 扶手 3 + 防滑条 4 = 21
static func stair_flight(steps: int = 8, width: float = 2.0, rise: float = 0.18,
		run: float = 0.28, seed_value: int = 0, wear: float = 0.55) -> Array:
	var out: Array = []
	var w := width * 0.5
	# 踏步
	for i in range(steps):
		out.append(_part(Vector3(0.0, rise * (float(i) + 0.5), -run * float(i)),
			Vector3(width, rise, run), "concrete", wear))
	# 侧板 2
	for sx in [-1.0, 1.0]:
		out.append(_part(Vector3(sx * (w - 0.03), rise * float(steps) * 0.5, -run * float(steps - 1) * 0.5),
			Vector3(0.06, rise * float(steps), run * float(steps)), "concrete", wear + 0.15))
	# 扶手立柱 4
	for i in range(4):
		var idx := int(float(i) / 3.0 * float(steps - 1))
		out.append(_part(Vector3(w - 0.06, rise * float(idx) + 0.50, -run * float(idx)),
			Vector3(0.04, 1.0, 0.04), "metal", wear + 0.2))
	# 扶手 3
	for i in range(3):
		var t := (float(i) + 0.5) / 3.0
		out.append(_part(Vector3(w - 0.06, rise * float(steps) * t + 0.98, -run * float(steps - 1) * t),
			Vector3(0.05, 0.05, run * float(steps) / 3.0), "metal", wear + 0.1))
	# 防滑条 4
	for i in range(4):
		var idx2 := int(float(i) / 3.0 * float(steps - 1))
		out.append(_part(Vector3(0.0, rise * (float(idx2) + 0.98), -run * float(idx2) - run * 0.35),
			Vector3(width - 0.10, 0.012, 0.04), "metal", wear + 0.5))
	return out

## 吸顶灯：灯座 + 灯罩 4 + 灯管 2 + 吊杆 = 8
static func ceiling_lamp(seed_value: int = 0, wear: float = 0.25) -> Array:
	var out: Array = []
	out.append(_part(Vector3(0, 0.02, 0), Vector3(0.28, 0.04, 0.28), "metal", wear))
	out.append(_part(Vector3(0, -0.06, 0), Vector3(0.04, 0.14, 0.04), "metal", wear))
	for i in range(4):
		var sx := -1.0 if i % 2 == 0 else 1.0
		var sz := -1.0 if i < 2 else 1.0
		out.append(_part(Vector3(sx * 0.16, -0.20, sz * 0.16), Vector3(0.03, 0.22, 0.03),
			"metal", wear))
	out.append(_part(Vector3(0, -0.30, 0), Vector3(0.52, 0.02, 0.20), "paper", 0.1))
	out.append(_part(Vector3(0, -0.32, 0), Vector3(0.46, 0.015, 0.14), "paper", 0.05))
	return out

## 管道：主管 6 + 法兰 3 + 支架 4 + 阀门 = 14
static func pipe_run(length: float = 2.4, seed_value: int = 0, wear: float = 0.4) -> Array:
	var out: Array = []
	for i in range(6):
		out.append(_part(Vector3(-length * 0.5 + length * (float(i) + 0.5) / 6.0, 0, 0),
			Vector3(length / 6.0 - 0.01, 0.14, 0.14), "metal", wear))
	for i in range(3):
		out.append(_part(Vector3(-length * 0.5 + length * (float(i) + 0.5) / 3.0, 0, 0),
			Vector3(0.04, 0.18, 0.18), "metal", wear + 0.2))
	for i in range(4):
		out.append(_part(Vector3(-length * 0.5 + length * (float(i) + 0.5) / 4.0, 0.14, 0),
			Vector3(0.03, 0.14, 0.03), "metal", wear + 0.3))
	out.append(_part(Vector3(length * 0.3, 0.12, 0), Vector3(0.10, 0.10, 0.22),
		"metal", wear + 0.15))
	return out

## 通风口：框 4 + 叶片 8 + 滤网 = 13
static func vent(width: float = 0.6, height: float = 0.35, seed_value: int = 0) -> Array:
	var out: Array = []
	var w := width * 0.5
	var h := height * 0.5
	for sy in [-1.0, 1.0]:
		out.append(_part(Vector3(0, sy * h, 0), Vector3(width, 0.03, 0.06), "metal", 0.3))
	for sx in [-1.0, 1.0]:
		out.append(_part(Vector3(sx * w, 0, 0), Vector3(0.03, height, 0.06), "metal", 0.3))
	for i in range(8):
		out.append(_part(Vector3(0, -h + height * (float(i) + 0.5) / 8.0, 0.01),
			Vector3(width - 0.06, 0.012, 0.04), "metal", 0.35))
	out.append(_part(Vector3(0, 0, -0.02), Vector3(width - 0.04, height - 0.04, 0.008),
		"metal", 0.4))
	return out

## ─────────── 生活杂物（资源点的视觉载体） ───────────

## 水桶：桶身 6 + 桶口 + 提手 2 + 水面 = 10
static func bucket(seed_value: int = 0, wear: float = 0.5) -> Array:
	var out: Array = []
	for i in range(6):
		var a := TAU * float(i) / 6.0
		out.append(_part(Vector3(sin(a) * 0.14, 0.15, cos(a) * 0.14),
			Vector3(0.14, 0.30, 0.06), "plastic", wear))
	out.append(_part(Vector3(0, 0.30, 0), Vector3(0.30, 0.03, 0.30), "plastic", wear + 0.1))
	for sx in [-1.0, 1.0]:
		out.append(_part(Vector3(sx * 0.16, 0.32, 0), Vector3(0.02, 0.20, 0.02), "metal", wear))
	out.append(_part(Vector3(0, 0.26, 0), Vector3(0.24, 0.01, 0.24), "paper", 0.05))
	return out

## 木箱：6 面 + 4 角柱 + 2 标签 + 3 捆扎 = 15
static func crate(seed_value: int = 0, wear: float = 0.45) -> Array:
	var out: Array = []
	var s := 0.22
	for i in range(2):
		for j in range(2):
			out.append(_part(Vector3((float(i) - 0.5) * s * 2.0, s, (float(j) - 0.5) * s * 2.0),
				Vector3(s * 2.0, 0.02, s * 2.0), "wood", wear))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(_part(Vector3(sx * s, s, sz * s), Vector3(0.05, s * 2.0, 0.05),
				"wood", wear + 0.1))
	for i in range(2):
		out.append(_part(Vector3(0, s * (0.6 + 0.8 * float(i)), s + 0.005),
			Vector3(0.14, 0.08, 0.008), "paper", wear + 0.2))
	for i in range(3):
		out.append(_part(Vector3(0, 0.06 + float(i) * 0.16, 0), Vector3(s * 2.05, 0.02, 0.03),
			"metal", wear + 0.3))
	return out

## 衣物堆：5 件折叠衣物
static func laundry(seed_value: int = 0, wear: float = 0.6) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	for i in range(5):
		out.append(_part(Vector3(rng.randf_range(-0.06, 0.06), 0.03 + float(i) * 0.045,
			rng.randf_range(-0.06, 0.06)),
			Vector3(rng.randf_range(0.22, 0.34), 0.04, rng.randf_range(0.18, 0.28)),
			"cloth", wear + rng.randf_range(0.0, 0.2)))
	return out

## 纸堆：8 叠纸 + 2 散页
static func paper_stack(seed_value: int = 0, wear: float = 0.3) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	for i in range(8):
		out.append(_part(Vector3(rng.randf_range(-0.01, 0.01), 0.01 + float(i) * 0.011,
			rng.randf_range(-0.01, 0.01)),
			Vector3(0.21, 0.010, 0.30), "paper", wear + rng.randf_range(0.0, 0.25)))
	for i in range(2):
		out.append(_part(Vector3(rng.randf_range(-0.20, 0.20), 0.004, rng.randf_range(-0.20, 0.20)),
			Vector3(0.21, 0.006, 0.30), "paper", wear + 0.4))
	return out

## 工具箱：箱体 4 + 盖 2 + 提手 + 锁扣 2 + 工具露出 3 = 12
static func toolbox(seed_value: int = 0, wear: float = 0.5) -> Array:
	var out: Array = []
	for i in range(2):
		for j in range(2):
			out.append(_part(Vector3((float(i) - 0.5) * 0.18, 0.08, (float(j) - 0.5) * 0.11),
				Vector3(0.18, 0.16, 0.11), "metal", wear))
	for i in range(2):
		out.append(_part(Vector3((float(i) - 0.5) * 0.18, 0.17, 0.0),
			Vector3(0.18, 0.03, 0.22), "metal", wear + 0.1))
	out.append(_part(Vector3(0, 0.21, 0), Vector3(0.14, 0.03, 0.03), "metal", wear + 0.2))
	for sx in [-1.0, 1.0]:
		out.append(_part(Vector3(sx * 0.09, 0.12, 0.115), Vector3(0.04, 0.05, 0.02),
			"metal", wear + 0.3))
	for i in range(3):
		out.append(_part(Vector3(-0.06 + float(i) * 0.06, 0.20, 0.0),
			Vector3(0.02, 0.06, 0.10), "metal", wear + 0.4))
	return out

## 水杯：杯身 4 + 水面 + 把手 = 6
static func cup(seed_value: int = 0, wear: float = 0.4) -> Array:
	var out: Array = []
	for i in range(4):
		var a := TAU * float(i) / 4.0
		out.append(_part(Vector3(sin(a) * 0.045, 0.05, cos(a) * 0.045),
			Vector3(0.06, 0.10, 0.02), "paper", wear))
	out.append(_part(Vector3(0, 0.095, 0), Vector3(0.09, 0.008, 0.09), "paper", 0.05))
	out.append(_part(Vector3(0.055, 0.06, 0), Vector3(0.02, 0.05, 0.02), "paper", wear + 0.2))
	return out
