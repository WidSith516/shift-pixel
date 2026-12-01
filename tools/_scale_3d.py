import pathlib

# 图太小：core 0.115 但相机 dist = extent*1.85，extent 用了 (hi-lo).length()*0.5，
# 节点分布约 2m → extent≈1.5 → dist≈2.8，但 fov 42 下 2m 物体占屏 ~40%。
# 实际只有 core 可见（1.4% 亮部），说明多数立方体仍然被剔除或太小。
# 关键：链路 cube 0.032 * width，在 900x620 里约 3px；证据 0.042 → 4px。
# 所以画面"有东西但很小"。把整体放大 2 倍并拉近相机。

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_3d.gd")
s = p.read_text(encoding="utf-8")
old = '''const SIZE_CORE := 0.115
const SIZE_HUB := 0.072
const SIZE_EVIDENCE := 0.042
const SIZE_DEFENSE := 0.056
const SIZE_RELATION := 0.048'''
new = '''## 尺寸整体放大（原值在 900px 视口里只有 3–5 px，几乎看不见）
const SIZE_CORE := 0.24
const SIZE_HUB := 0.15
const SIZE_EVIDENCE := 0.095
const SIZE_DEFENSE := 0.12
const SIZE_RELATION := 0.105'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("layout sizes x2")

p2 = pathlib.Path(r"D:\shift-pixel\prototype\psyche_graph_3d_view.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace("const LINK_CUBE := 0.032", "const LINK_CUBE := 0.052")
s2 = s2.replace("const LINK_STEP := 0.046", "const LINK_STEP := 0.058")
s2 = s2.replace("	var dist := extent * 1.85", "	var dist := extent * 1.45")
s2 = s2.replace("	camera.fov = 42.0", "	camera.fov = 38.0")
p2.write_text(s2, encoding="utf-8")
print("link cubes bigger + camera closer")
