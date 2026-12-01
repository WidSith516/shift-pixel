"""Enable per-slot overrides at runtime (preset + local swap), and stamp the
preset id so per-strand jitter stays deterministic."""
import io

H = r"prototype/avatar_hair.gd"
h = io.open(H, encoding="utf-8").read()
old = '''static func build(style_id: String, overrides: Dictionary = {}) -> Array:
	var p: Dictionary = (PRESETS.get(style_id, {}) as Dictionary).duplicate(true)
	for k in overrides:
		p[str(k)] = overrides[k]'''
new = '''static func build(style_id: String, overrides: Dictionary = {}) -> Array:
	var p: Dictionary = (PRESETS.get(style_id, {}) as Dictionary).duplicate(true)
	# 预设 + 局部换装：overrides 里可以只给某个槽位（如 {"fringe": "f_side"}）
	for k in overrides:
		p[str(k)] = overrides[k]
	p["id"] = style_id'''
if old in h:
    h = h.replace(old, new, 1)
    io.open(H, "w", encoding="utf-8", newline="\n").write(h)
    print("build(): preset + slot overrides")
else:
    print("WARN build not matched")

P = r"prototype/body_shape.gd"
s = io.open(P, encoding="utf-8").read()
old2 = '''	var built: Array = HAIRGEN.build(hair_id)'''
new2 = '''	# avatar 里可以带 hair_slots 做"预设 + 局部换装"（只换刘海/尾巴等）
	var slot_ov: Dictionary = avatar.get("hair_slots", {})
	var built: Array = HAIRGEN.build(hair_id, slot_ov)'''
if old2 in s:
    s = s.replace(old2, new2, 1)
    io.open(P, "w", encoding="utf-8", newline="\n").write(s)
    print("body_shape: hair_slots wired")
else:
    print("WARN body_shape hair call not matched")
