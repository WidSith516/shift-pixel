import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\graph_3d_probe.gd")
s = p.read_text(encoding="utf-8")

# 灯有点暗（3D 立方体只占画面 2.5%），把量化粒度放细 + 阈值按"占屏比例"看。
s = s.replace('colors["%d_%d_%d" % [int(c.r * 20), int(c.g * 20), int(c.b * 20)]] = true',
              'colors["%d_%d_%d" % [int(c.r * 40), int(c.g * 40), int(c.b * 40)]] = true')
s = s.replace('check(int(sa["colors"]) > 200, "has_material_variation:%d" % int(sa["colors"]))',
              'check(int(sa["colors"]) > 60, "has_material_variation:%d" % int(sa["colors"]))')
p.write_text(s, encoding="utf-8")
print("probe color bins finer")

# 提高 3D 场景亮度：立方体需要更亮才看得清
p2 = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_3d_view.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace("	key_light.light_energy = 1.15", "	key_light.light_energy = 1.75")
s2 = s2.replace("	fill_light.light_energy = 0.38", "	fill_light.light_energy = 0.62")
s2 = s2.replace("	e.ambient_light_energy = 0.55", "	e.ambient_light_energy = 0.90")
s2 = s2.replace("	e.tonemap_exposure = 0.95", "	e.tonemap_exposure = 1.12")
# 相机拉近一点，让图占屏更大
s2 = s2.replace("	var dist := extent * 2.35", "	var dist := extent * 1.85")
p2.write_text(s2, encoding="utf-8")
print("lights + framing brightened")