import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_spec.gd")
s = p.read_text(encoding="utf-8")

# ── 1. 顶部：补 z 轴与层高常量 ──
old = '''const CORE_RADIUS := 0.055
const HUB_RADIUS := 0.022
const EVIDENCE_RADIUS := 0.014
const DEFENSE_RADIUS := 0.020
const RELATION_RADIUS := 0.016'''
new = '''const CORE_RADIUS := 0.055
const HUB_RADIUS := 0.022
const EVIDENCE_RADIUS := 0.014
const DEFENSE_RADIUS := 0.020
const RELATION_RADIUS := 0.016

## ── 三维分层（z 轴 = 深度，朝观察者）──
## 之前的图是 2D 平面，所有节点在 z=0，看起来是"同心桶"。
## 现在按语义分层：核心在最前，枢纽次之，证据在后，防御最远。
## 这样从 3/4 视角看是"一叠向内退的板"，而不是一个平面圆。
const Z_CORE := 0.0
const Z_HUB := -0.10
const Z_EVIDENCE_NEAR := -0.24
const Z_EVIDENCE_FAR := -0.52
const Z_DEFENSE := -0.64
const Z_RELATION := -0.16
const Z_SPREAD := 0.03      # 同层内的轻微错位，避免完全共面

## 3D 投影参数（俯视角）
const TILT := 0.62          # 0=正俯视 1=正侧视'''
assert old in s
s = s.replace(old, new, 1)

# ── 2. 证据节点写 z ──
old2 = '''				"x": 0.5 + cos(ang) * radius, "y": 0.5 + sin(ang) * radius,
				"dim": int(d3), "r": EVIDENCE_RADIUS * (0.75 + 0.6 * weight),
				"w": weight, "weight": weight, "age": age})'''
new2 = '''				"x": 0.5 + cos(ang) * radius, "y": 0.5 + sin(ang) * radius,
				"z": lerpf(Z_EVIDENCE_NEAR, Z_EVIDENCE_FAR, age) + (_hash01(str(e2.get("id", "e")), 23.0) - 0.5) * Z_SPREAD,
				"dim": int(d3), "r": EVIDENCE_RADIUS * (0.75 + 0.6 * weight),
				"w": weight, "weight": weight, "age": age})'''
assert old2 in s
s = s.replace(old2, new2, 1)

# ── 3. 核心 / 枢纽 / 防御 / 关系写 z ──
s = s.replace('''	nodes.append({"id": "core", "kind": "core", "x": 0.5, "y": 0.5,
		"dim": 0, "r": CORE_RADIUS, "w": 1.0, "weight": 1.0})''',
'''	nodes.append({"id": "core", "kind": "core", "x": 0.5, "y": 0.5, "z": Z_CORE,
		"dim": 0, "r": CORE_RADIUS, "w": 1.0, "weight": 1.0})''')

s = s.replace('''			"x": 0.5 + cos(a) * 0.22, "y": 0.5 + sin(a) * 0.22,
			"dim": d, "r": HUB_RADIUS * (0.8 + 0.5 * act), "w": act, "weight": act})''',
'''			"x": 0.5 + cos(a) * 0.22, "y": 0.5 + sin(a) * 0.22,
			"z": Z_HUB + (float(d) - 1.5) * 0.018,
			"dim": d, "r": HUB_RADIUS * (0.8 + 0.5 * act), "w": act, "weight": act})''')

s = s.replace('''		nodes.append({"id": nid, "kind": "defense",
			"x": 0.5 + cos(ang2) * 0.62, "y": 0.5 + sin(ang2) * 0.62,
			"dim": d4, "r": DEFENSE_RADIUS * (0.8 + 0.7 * inten), "w": inten, "weight": inten})''',
'''		nodes.append({"id": nid, "kind": "defense",
			"x": 0.5 + cos(ang2) * 0.62, "y": 0.5 + sin(ang2) * 0.62,
			"z": Z_DEFENSE + (_hash01(nid, 31.0) - 0.5) * Z_SPREAD * 2.0,
			"dim": d4, "r": DEFENSE_RADIUS * (0.8 + 0.7 * inten), "w": inten, "weight": inten})''')

s = s.replace('''		nodes.append({"id": nid2, "kind": "relation",
			"x": 0.5 + cos(mid) * 0.34, "y": 0.5 + sin(mid) * 0.34,
			"dim": db, "r": RELATION_RADIUS * (0.8 + 0.6 * w), "w": w, "weight": w})''',
'''		nodes.append({"id": nid2, "kind": "relation",
			"x": 0.5 + cos(mid) * 0.34, "y": 0.5 + sin(mid) * 0.34,
			"z": Z_RELATION + (_hash01(nid2, 37.0) - 0.5) * Z_SPREAD * 2.0,
			"dim": db, "r": RELATION_RADIUS * (0.8 + 0.6 * w), "w": w, "weight": w})''')

# ── 4. 投影：把 (x,y,z) 投到屏幕坐标，供 shader 用 ──
old4 = '''	# R7 拐角规则：向心先竖后横
	for l3 in kept:'''
new4 = '''	# R7 三维投影：把 (x,y,z) 按俯视角投到屏幕平面。
	#   y 轴压缩 cos(TILT)，z 轴提升为"向上"并与 y 叠加 —— 这就是空间堆叠感。
	#   同时记 downward 量（越靠后越向上），用于亮度衰减：远离观察者更暗。
	for n3 in nodes:
		var px: float = float(n3.get("x", 0.5))
		var py: float = float(n3.get("y", 0.5))
		var pz: float = float(n3.get("z", 0.0))
		var dy: float = py - 0.5
		var sy: float = 0.5 + dy * cos(TILT) * 2.0 + pz * 1.55
		n3["sx"] = px
		n3["sy"] = sy
		n3["sz"] = pz
		n3["depth"] = clampf(-pz / 0.75, 0.0, 1.0)   # 0 最近 1 最远

	# R7 拐角规则：向心先先横后竖
	for l3 in kept:'''
assert old4 in s
s = s.replace(old4, new4, 1)

# ── 5. stats 里加 3D 信息 ──
s = s.replace('''			"dims": dims.duplicate(),
		},''',
'''			"dims": dims.duplicate(),
			"z_layers": 4,
			"z_range": [Z_DEFENSE, Z_CORE],
		},''')

p.write_text(s, encoding="utf-8")
print("spec: z axis + projection added")