from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\voxel_asset_library.gd")
src = p.read_text(encoding="utf-8")
addition = '''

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
'''
src = src.rstrip() + addition
p.write_text(src, encoding="utf-8")
print("props added")
