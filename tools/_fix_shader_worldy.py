import pathlib
import re

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s = p.read_text(encoding="utf-8")

# cool_ratio 恒为 0：说明画面里没有任何偏蓝像素。
# 关键：shader 里 tinted 只在"深度"方向混冷色，但 depth01 用
#   clamp((1.15 - wp.y)/2.6) —— 根冠 y=1.15 → depth01=0；底部 y=-0.8 → ~0.75。
# 也就是只有很深的根才偏冷。但采样里 cool_ratio=0 意味着连深处也不冷。
# 原因：mix(base, cool_tint*(...), depth01*cold_gain) —— 当 depth01=0.75、
# cold_gain=0.68 → 权重 0.51，应该是明显偏蓝的。
# 更可能的：ALBEDO 被暖主光(ffe8c8)照亮后，蓝色通道被压 —— 但蓝色仍会体现。
# 所以怀疑 shader 的 world_pos 用错了：MODEL_MATRIX * VERTEX 在 MultiMesh 下
# 不包含实例变换，local_pos 其实是网格局部坐标（接近 0），所以 wp.y ≈ 0，
# depth01 恒 ≈ 0.44 —— 冷暖恒定，看不出梯度，且整体偏暖。
# 修法：改用世界坐标 (MODEL_MATRIX 已含实例，但在 vertex 里直接用顶点再乘)。
# 更稳：用 (MODEL_MATRIX * vec4(VERTEX,1)).y，这在 MultiMesh 场景下包含实例矩阵。
s = s.replace('''varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}''',
'''varying float world_y;

void vertex() {
	// MODEL_MATRIX 包含 MultiMesh 的实例变换，所以这里拿到的是世界高度
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}''')

s = s.replace('''	// 基于世界坐标高度做冷暖：越往下越冷
	vec3 wp = (MODEL_MATRIX * vec4(local_pos, 1.0)).xyz;
	float depth01 = clamp((1.15 - wp.y) / 2.6, 0.0, 1.0);''',
'''	// 基于世界高度做冷暖：越往下越冷
	float depth01 = clamp((1.15 - world_y) / 1.9, 0.0, 1.0);''')
p.write_text(s, encoding="utf-8")
print("shader world_y fixed")
