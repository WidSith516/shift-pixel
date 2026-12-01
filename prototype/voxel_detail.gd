extends RefCounted
## 体素细节 + 材质磨损（SHIFT_空间骨架与生存资源规格_v1.0.md 的 C 节）。
##
## 目标不是"更多的方块"，而是让体素表面读得出**建造的过程与使用的年岁**：
##  - 倒角：每块体素边缘收 0.012–0.03 m，产生真实的接缝阴影
##  - 缝线：相邻体素之间留 0.006 m 的沟，避免整面墙像单块板
##  - 磨损：按位置（门口、地面、墙角）与使用年限分层叠加污渍色
##  - 材质：结构/饰面/金属三类，各自有磨损曲线
##
## 全部程序生成，不采样任何外部图片。

const GEOMETRY = preload("res://voxel_geometry.gd")

## 磨损强度分层（0 = 全新，1 = 重度使用）
const WEAR_DOOR_THRESHOLD := 0.55
const WEAR_FLOOR_TRAFFIC := 0.42
const WEAR_WALL_CORNER := 0.30

## 材质族：颜色 / 金属度 / 粗糙度 / 磨损上限
const FAMILIES := {
	"structure": {"base": Color("8c9a94"), "metal": 0.0, "rough": 0.92, "max_wear": 0.55},
	"finish":    {"base": Color("a9b4ac"), "metal": 0.0, "rough": 0.78, "max_wear": 0.45},
	"metal":     {"base": Color("b4c2c4"), "metal": 0.65, "rough": 0.42, "max_wear": 0.30},
	"floor":     {"base": Color("7f918c"), "metal": 0.0, "rough": 0.86, "max_wear": 0.62},
	"fixture":   {"base": Color("9aa6a0"), "metal": 0.25, "rough": 0.60, "max_wear": 0.35},
}

## 污渍色：磨损处叠加的暗黄/灰绿
const GRIME := Color("5c5f4e")
const RUST := Color("a34a24")
const CHALK := Color("c9cfc0")

static func build_mesh(bevel: float = 0.018, seam: float = 0.006) -> ArrayMesh:
	## 带倒角 + 缝线的体素模板。seam 让相邻体素之间有可见沟。
	var inset := clampf(bevel + seam * 0.5, 0.004, 0.08)
	return GEOMETRY.create(inset)

static func make_material(family: String, wear: float, rng_seed: int) -> StandardMaterial3D:
	var spec: Dictionary = FAMILIES.get(family, FAMILIES["structure"])
	var mat := StandardMaterial3D.new()
	var base: Color = spec.base
	var max_wear: float = float(spec.max_wear)
	var w: float = clampf(wear, 0.0, 1.0) * max_wear
	var relative: float = clampf(wear, 0.0, 1.0)
	# 金属先锈（红分量上升），再叠灰垢；其他族只叠灰垢
	if family == "metal" and relative > 0.25:
		base = base.lerp(RUST, (relative - 0.25) * 1.1)
	base = base.lerp(GRIME, w * 0.55)
	# 高点被磨亮：粗糙度下降、金属度微升
	mat.albedo_color = base
	mat.roughness = clampf(float(spec.rough) - w * 0.25, 0.12, 1.0)
	mat.metallic = clampf(float(spec.metal) + w * 0.08, 0.0, 1.0)
	mat.metallic_specular = 0.4 + w * 0.2
	# 轻微顶点色抖动，避免大面积完全同色
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return mat

## 根据体素在世界中的位置推断磨损量
static func wear_at(kind: String, world_pos: Vector3, room_age: float, door_distance: float,
		floor_level: float) -> float:
	var wear := 0.0
	# 使用年限
	wear += clampf(room_age, 0.0, 1.0) * 0.28
	# 门口 1.2 m 内磨损明显加重
	if door_distance < 1.2:
		wear += WEAR_DOOR_THRESHOLD * (1.0 - door_distance / 1.2)
	# 地面交通：越靠地面越脏
	if kind == "floor" or world_pos.y < floor_level + 0.6:
		wear += WEAR_FLOOR_TRAFFIC * clampf(1.0 - (world_pos.y - floor_level) / 1.8, 0.0, 1.0)
	# 墙角：两面靠墙的位置积灰
	if kind == "wall" and world_pos.y > floor_level + 2.2:
		wear += WEAR_WALL_CORNER * 0.5
	# 确定性抖动（同一位置每次相同）
	var h := absf(sin(world_pos.x * 12.9898 + world_pos.z * 78.233 + world_pos.y * 37.719) * 43758.5453)
	wear += (h - floorf(h)) * 0.12
	return clampf(wear, 0.0, 1.0)

## 顶点色抖动：给同一块体素内制造轻微明暗差
static func vertex_tint(base: Color, wear: float, jitter: float) -> Color:
	var tinted := base
	tinted = tinted.lerp(GRIME, wear * 0.5)
	tinted = tinted.lerp(CHALK, clampf(jitter, 0.0, 1.0) * 0.10 * (1.0 - wear))
	return tinted

## 材质族判定
static func family_for(key: String) -> String:
	match key:
		"floor":
			return "floor"
		"wall", "trim":
			return "finish"
		"corridor", "buffer":
			return "floor"
		"stair":
			return "metal"
		"door":
			return "metal"
		"observer":
			return "fixture"
	return "structure"