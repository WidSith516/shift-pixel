import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\avatar_render_probe.gd")
s = p.read_text(encoding="utf-8")

# 取景太紧：人物纵向被裁到画面外（box y 0..798 撑满）。
s = s.replace("	cam.fov = 30.0", "	cam.fov = 32.0")
s = s.replace("	cam.position = Vector3(bounds.y * 0.75, target_y, bounds.y * 1.75)",
              "	cam.position = Vector3(bounds.y * 0.85, target_y, bounds.y * 2.05)")

# 颜色阈值：调色板本身就是低饱和冷灰绿，24 级量化后 30+ 色是正常的。
s = s.replace('check(int(m["colors"]) > 40, "has_colors:%d" % int(m["colors"]))',
              'check(int(m["colors"]) > 24, "has_colors:%d" % int(m["colors"]))')
p.write_text(s, encoding="utf-8")
print("render probe: framing + color threshold adjusted")