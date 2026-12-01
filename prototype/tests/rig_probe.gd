extends SceneTree
## 体型与骨骼探针。
##
## 验证四件事（对应"身体是一根方条、姿态僵硬"的反馈）：
##   1. 躯干真的有凹凸：腰部截面宽度 < 胸部 < 肩部，且腰比髋窄
##   2. 四肢有锥度：大腿根部 > 膝 > 踝；上臂 > 肘 > 腕
##   3. 骨骼数量与层级齐备，每个骨节都有几何
##   4. 六种动作彼此不同（签名不同），且同一动作随时间变化（真的在动）

const SHAPE = preload("res://body_shape.gd")
const RIG = preload("res://voxel_rig.gd")
const BODY = preload("res://voxel_body.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("RG PASS | ", label)
	else:
		failures.append(label)
		printerr("RG FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var factory = FACTORY.new()
	factory.setup(20261108)
	var roster: Array = factory.make_roster(8, 20261108)
	var avatar: Dictionary = ((roster[0] as Dictionary).get("avatar", {}) as Dictionary).duplicate(true)
	# 这一段验的是"标准身材"的截面关系，所以把比例钉在 1.72m/标准腿长臂长，
	# 参数化骨架（身高/腿长/臂长缩放）另由 avatar_variety_probe 覆盖。
	avatar["proportions"] = {"height_m": 1.72, "leg_h": 0.62, "arm_h": 0.57,
		"shoulder_mult": 1.0, "hip_mult": 1.0, "limb_mult": 1.0, "chest_mult": 1.0}
	var body := {"fatigue": 10, "wellness": 95, "sick": false, "injured": false, "anger": 15, "build": 1.0}
	var palette := {"skin": Color(0.78, 0.65, 0.55), "cloth": Color(0.36, 0.42, 0.40),
		"trouser": Color(0.22, 0.25, 0.27), "shoe": Color(0.15, 0.16, 0.17),
		"hair": Color(0.12, 0.10, 0.09), "gauze": Color(0.86, 0.85, 0.79)}

	var parts: Array = SHAPE.build_person(avatar, body, palette)
	check(parts.size() >= 55, "part_count:%d" % parts.size())

	# ── 1. 躯干凹凸：按高度取该层最大宽度 ──
	var w_hip := _width_in(parts, "torso", SHAPE.Y_HIP - 0.005, SHAPE.Y_HIP + 0.06)
	var w_waist := _width_in(parts, "torso", SHAPE.Y_WAIST - 0.02, SHAPE.Y_WAIST + 0.02)
	var w_chest := _width_in(parts, "torso", SHAPE.Y_CHEST - 0.03, SHAPE.Y_CHEST + 0.03)
	var w_shoulder := _width_in(parts, "torso", SHAPE.Y_SHOULDER - 0.06, SHAPE.Y_SHOULDER)
	check(w_waist < w_hip, "waist_narrower_than_hip:%.3f<%.3f" % [w_waist, w_hip])
	check(w_waist < w_chest, "waist_narrower_than_chest:%.3f<%.3f" % [w_waist, w_chest])
	check(w_chest < w_shoulder, "chest_narrower_than_shoulder:%.3f<%.3f" % [w_chest, w_shoulder])

	# 深度也要有变化（不是只有宽度变）
	var d_waist := _depth_in(parts, "torso", SHAPE.Y_WAIST)
	var d_chest := _depth_in(parts, "torso", SHAPE.Y_CHEST - 0.02)
	check(absf(d_waist - d_chest) > 0.005, "torso_depth_varies:%.3f vs %.3f" % [d_waist, d_chest])

	# ── 2. 四肢锥度 ──
	var r_hip := _limb_width_near(parts, ["thigh_l", "thigh_r"], SHAPE.Y_HIP - 0.05)
	var r_knee := _limb_width_near(parts, ["thigh_l", "shin_l"], SHAPE.Y_KNEE)
	var r_ankle := _limb_width_near(parts, ["shin_l", "shin_r"], 0.10)
	check(r_hip > r_knee, "thigh_tapers:%.3f>%.3f" % [r_hip, r_knee])
	check(r_knee > r_ankle, "shin_tapers:%.3f>%.3f" % [r_knee, r_ankle])

	var a_shoulder := _limb_width_near(parts, ["upperarm_l", "upperarm_r"], SHAPE.SHOULDER_TOP - 0.02)
	var a_elbow := _limb_width_near(parts, ["upperarm_l", "forearm_l"], SHAPE.ELBOW_Y)
	var a_wrist := _limb_width_near(parts, ["forearm_l", "forearm_r"], 0.89)
	check(a_shoulder >= a_elbow, "upperarm_tapers:%.3f>=%.3f" % [a_shoulder, a_elbow])
	check(a_elbow > a_wrist, "forearm_tapers:%.3f>%.3f" % [a_elbow, a_wrist])

	# 手部：掌 + 指 + 拇，至少 3 块
	var hand_parts := 0
	for p in parts:
		if str((p as Dictionary).get("slot", "")) in ["palm", "fingers", "thumb"]:
			hand_parts += 1
	check(hand_parts == 6, "hands_have_palm_fingers_thumb:%d" % hand_parts)

	# 臀与三角肌：凹凸关系的直接证据
	var has_glute := false
	var has_deltoid := false
	for p in parts:
		var slot := str((p as Dictionary).get("slot", ""))
		if slot == "glute":
			has_glute = true
		if slot == "deltoid":
			has_deltoid = true
	check(has_glute, "has_glute_bulge")
	check(has_deltoid, "has_deltoid_cap")

	# ── 3. 骨骼 ──
	var spec: Dictionary = SHAPE.rig_spec()
	check(spec.size() >= 17, "bone_count:%d" % spec.size())
	var rig = RIG.new()
	var holder := Node3D.new()
	root.add_child(holder)
	rig.build(holder, parts, 0.035)
	await process_frame
	check(rig.bones.size() == spec.size(), "all_bones_built:%d" % rig.bones.size())
	check(rig.chunks.size() >= 12, "bone_chunks:%d" % rig.chunks.size())
	check(int(rig.last_bone_stats.get("cells", 0)) > 1400, "rig_cells:%d" % int(rig.last_bone_stats.get("cells", 0)))

	# 体素实例缩放：**headless 的 Dummy 渲染器不保存 MultiMesh 实例缓冲**，
	# 读回来永远是单位变换，所以这条只能在真实渲染器下验证。
	# 真实渲染的验证见 tests/avatar_render_probe.gd（窗口模式，量像素包围盒）。
	if DisplayServer.get_name() != "headless":
		var first_chunk: Node3D = rig.chunks.values()[0]
		var mmi: MultiMeshInstance3D = null
		for c in first_chunk.get_children():
			if c is MultiMeshInstance3D:
				mmi = c
				break
		check(mmi != null, "chunk_has_multimesh")
		if mmi != null and mmi.multimesh != null and mmi.multimesh.instance_count > 0:
			var sc: float = mmi.multimesh.get_instance_transform(0).basis.get_scale().x
			var want := float(rig.last_bone_stats.get("cell", 0.035)) * 0.96
			check(absf(sc - want) < 0.0005, "voxel_scaled_to_cell:%.4f want %.4f" % [sc, want])
	else:
		print("RG SKIP | voxel instance scale (headless dummy renderer)")

	# 父子关系正确
	var thigh_parent := str((spec["shin_l"] as Dictionary).get("parent", ""))
	check(thigh_parent == "thigh_l", "shin_parented_to_thigh:%s" % thigh_parent)

	# ── 4. 动作 ──
	var sigs := {}
	for st in ["idle", "walk", "carry", "sit", "lean", "reach"]:
		rig.set_state(st)
		rig.animate(0.35)
		sigs[st] = rig.pose_signature()
	check(sigs.size() == 6, "six_states")
	var uniq := {}
	for k in sigs:
		uniq[sigs[k]] = true
	check(uniq.size() == 6, "states_are_distinct:%d/6" % uniq.size())

	# 同一动作随时间变化（真的在动，不是定格）
	rig.set_state("walk")
	rig.animate(0.30)
	var a := rig.pose_signature()
	rig.animate(0.30)
	var b := rig.pose_signature()
	check(a != b, "walk_animates_over_time")

	rig.set_state("idle")
	rig.animate(0.30)
	var i1 := rig.pose_signature()
	rig.animate(0.30)
	var i2 := rig.pose_signature()
	check(i1 != i2, "idle_animates_over_time")

	# 走路时两条腿角度应相反（不是同手同脚）
	rig.set_state("walk")
	rig.animate(0.20)
	var rl: float = (rig.bones["thigh_l"] as Node3D).rotation.x
	var rr: float = (rig.bones["thigh_r"] as Node3D).rotation.x
	check(signf(rl) != signf(rr) or absf(rl + rr) < 0.06, "walk_legs_counter_swing:%.3f/%.3f" % [rl, rr])
	var al: float = (rig.bones["upperarm_l"] as Node3D).rotation.x
	var ar: float = (rig.bones["upperarm_r"] as Node3D).rotation.x
	check(signf(al) != signf(ar) or absf(al + ar) < 0.06, "walk_arms_counter_swing:%.3f/%.3f" % [al, ar])
	# 手臂与同侧腿反向
	check(signf(al) != signf(rl) or absf(al + rl) < 0.06, "arm_opposes_same_side_leg:%.3f vs %.3f" % [al, rl])

	# 坐姿：大腿应接近水平（旋转接近 -pi/2）
	rig.set_state("sit")
	rig.animate(0.1)
	check(absf((rig.bones["thigh_l"] as Node3D).rotation.x) > 1.2, "sit_thigh_horizontal:%.2f" % (rig.bones["thigh_l"] as Node3D).rotation.x)

	print("RG SUMMARY | passes=%d failures=%d w[hip=%.3f waist=%.3f chest=%.3f shoulder=%.3f]"
		% [passes, failures.size(), w_hip, w_waist, w_chest, w_shoulder])
	quit(0 if failures.is_empty() else 1)


func _width_in(parts: Array, slot: String, y_lo: float, y_hi: float) -> float:
	var best := 0.0
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) != slot:
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		if c.y >= y_lo and c.y <= y_hi:
			var sz: Vector3 = d.get("size", Vector3.ZERO)
			best = maxf(best, sz.x)
	return best


func _depth_in(parts: Array, slot: String, y: float) -> float:
	for p in parts:
		var d: Dictionary = p
		if str(d.get("slot", "")) != slot:
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		if absf(c.y - y) < 0.03:
			var sz: Vector3 = d.get("size", Vector3.ZERO)
			return sz.z
	return 0.0


## 取最接近 y 的指定骨节部件宽度（同一段肢体多个切片，取最近的那个）
func _limb_width_near(parts: Array, bone_names: Array, y: float) -> float:
	var best_d := 999.0
	var best_w := 0.0
	for p in parts:
		var d: Dictionary = p
		if not (str(d.get("bone", "")) in bone_names):
			continue
		var c: Vector3 = d.get("center", Vector3.ZERO)
		var dist := absf(c.y - y)
		if dist < best_d:
			best_d = dist
			var sz: Vector3 = d.get("size", Vector3.ZERO)
			best_w = sz.x
	return best_w
