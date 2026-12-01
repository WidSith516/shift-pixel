from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\asset_library_probe.gd")
src = p.read_text(encoding="utf-8")
addition = '''	# ── 头发与体型（体素角色） ──
	var FACTORY = preload("res://resident_factory.gd")
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(12, 20261108)
	var hair_shapes: Dictionary = {}
	var hair_colors: Dictionary = {}
	var dim_combos: Dictionary = {}
	for person in roster:
		var av: Dictionary = person.avatar
		if av.has("hair") and not (av.hair as Dictionary).is_empty():
			hair_shapes[str(av.hair.shape)] = true
		if av.has("hair_color"):
			hair_colors[str(av.hair_color.id)] = true
		if av.has("body_dims"):
			var key := "%s|%s|%s|%s" % [
				str(av.body_dims.get("shoulder_width", {}).get("id", "")),
				str(av.body_dims.get("hip_width", {}).get("id", "")),
				str(av.body_dims.get("chest_depth", {}).get("id", "")),
				str(av.body_dims.get("limb_girth", {}).get("id", ""))]
			dim_combos[key] = true
	check(hair_shapes.size() >= 4, "hair_shapes_varied:%d" % hair_shapes.size())
	check(hair_colors.size() >= 2, "hair_colors_varied:%d" % hair_colors.size())
	check(dim_combos.size() >= 6, "body_dim_combos:%d" % dim_combos.size())
	# 四维度都在
	var all_dims := true
	for person in roster:
		var av2: Dictionary = person.avatar
		for k in ["shoulder_width", "hip_width", "chest_depth", "limb_girth"]:
			if not (av2.get("body_dims", {}) as Dictionary).has(k):
				all_dims = false
	check(all_dims, "all_four_dims_present")
'''
anchor = "	var counts := {}"
if anchor in src:
    src = src.replace(anchor, addition + "\n" + anchor, 1)
    p.write_text(src, encoding="utf-8")
    print("probe extended")
else:
    print("ANCHOR NOT FOUND")
