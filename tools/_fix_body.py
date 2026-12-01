from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\resident_factory.gd")
src = p.read_text(encoding="utf-8")

# make_avatar 里加 hair / body_dims
old = '''func make_avatar() -> Dictionary:
	var parts: Dictionary = avatar_parts'''
new = '''func make_avatar() -> Dictionary:
	var parts: Dictionary = avatar_parts
	# 头发：独立槽位，14 种发型 × 7 种发色
	var hair_list: Array = parts.get("hair", [])
	var hair: Dictionary = hair_list[rng.randi_range(0, hair_list.size() - 1)] if not hair_list.is_empty() else {}
	var color_list: Array = parts.get("hair_colors", [])
	var hair_color: Dictionary = {}
	if not color_list.is_empty():
		var total_w := 0.0
		for c in color_list:
			total_w += float(c.get("weight", 1.0))
		var roll := rng.randf() * total_w
		var cur := 0.0
		for c in color_list:
			cur += float(c.get("weight", 1.0))
			if roll <= cur:
				hair_color = c
				break
		if hair_color.is_empty():
			hair_color = color_list[color_list.size() - 1]
	# 身体四维度：肩宽/髂宽/胸廓/肢体粗细，各三档自由组合
	var dims: Dictionary = parts.get("body_dims", {})
	var body_dims := {}
	for key in ["shoulder_width", "hip_width", "chest_depth", "limb_girth"]:
		var opts: Array = dims.get(key, [])
		if opts.is_empty():
			continue
		var pick: Dictionary = opts[rng.randi_range(0, opts.size() - 1)]
		body_dims[key] = {"id": str(pick.id), "label": str(pick.label), "mult": float(pick.mult)}'''
if old in src:
    src = src.replace(old, new, 1)
    print("avatar head patched")
else:
    print("ANCHOR A NOT FOUND")

# 返回值里加 hair / hair_color / body_dims
old2 = '''	return {
		"head": head,
		"face_cover": cover,'''
new2 = '''	return {
		"head": head,
		"hair": hair,
		"hair_color": hair_color,
		"body_dims": body_dims,
		"face_cover": cover,'''
if old2 in src:
    src = src.replace(old2, new2, 1)
    print("return patched")
else:
    print("ANCHOR B NOT FOUND")

# 比例计算加入 body_dims
old3 = '''		"proportions": {
			"height_m": snappedf(total_h, 0.01),
			"torso_h": torso_h,
			"leg_h": snappedf(leg_upper + leg_lower, 0.01),
			"arm_h": snappedf(arm_upper + arm_lower, 0.01),
			"leg_ratio": snappedf((leg_upper + leg_lower) / maxf(total_h, 0.01), 0.01),
		},'''
new3 = '''		"proportions": {
			"height_m": snappedf(total_h, 0.01),
			"torso_h": torso_h,
			"leg_h": snappedf(leg_upper + leg_lower, 0.01),
			"arm_h": snappedf(arm_upper + arm_lower, 0.01),
			"leg_ratio": snappedf((leg_upper + leg_lower) / maxf(total_h, 0.01), 0.01),
			"shoulder_mult": float(body_dims.get("shoulder_width", {}).get("mult", 1.0)),
			"hip_mult": float(body_dims.get("hip_width", {}).get("mult", 1.0)),
			"chest_mult": float(body_dims.get("chest_depth", {}).get("mult", 1.0)),
			"limb_mult": float(body_dims.get("limb_girth", {}).get("mult", 1.0)),
		},'''
if old3 in src:
    src = src.replace(old3, new3, 1)
    print("proportions patched")
else:
    print("ANCHOR C NOT FOUND")

p.write_text(src, encoding="utf-8")
print("done")
