import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\fractal_shader_probe.gd")
s = p.read_text(encoding="utf-8")

# 字典字面量后直接 [name] 索引，GDScript 解析不了。
# 先把四份参数建成一个字典，再按键取。
old = '''	var shots := {}
	for name in ["calm", "fragmented", "occluded", "dense"]:
		var prof := {
			"calm": {"fragmentation": 0.15, "occlusion": 0.10, "arousal": 0.25, "testimony": 0.2, "seed": 0.31},
			"fragmented": {"fragmentation": 0.92, "occlusion": 0.20, "arousal": 0.55, "testimony": 0.3, "seed": 0.31},
			"occluded": {"fragmentation": 0.30, "occlusion": 0.95, "arousal": 0.40, "testimony": 0.3, "seed": 0.31},
			"dense": {"fragmentation": 0.35, "occlusion": 0.20, "arousal": 0.40, "testimony": 0.95, "seed": 0.31},
		}[name]
		view.apply_profile(prof)'''
new = '''	var profiles := {
		"calm": {"fragmentation": 0.15, "occlusion": 0.10, "arousal": 0.25, "testimony": 0.20, "seed": 0.31},
		"fragmented": {"fragmentation": 0.92, "occlusion": 0.20, "arousal": 0.55, "testimony": 0.30, "seed": 0.31},
		"occluded": {"fragmentation": 0.30, "occlusion": 0.95, "arousal": 0.40, "testimony": 0.30, "seed": 0.31},
		"dense": {"fragmentation": 0.35, "occlusion": 0.20, "arousal": 0.40, "testimony": 0.95, "seed": 0.31},
	}
	var shots := {}
	for name in ["calm", "fragmented", "occluded", "dense"]:
		var prof: Dictionary = profiles[name]
		view.apply_profile(prof)'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("probe literal index fixed")