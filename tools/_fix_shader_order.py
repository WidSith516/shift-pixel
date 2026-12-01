import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\shaders\psyche_graph_voxel.gdshader")
s = p.read_text(encoding="utf-8")

seg = '''float segment_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float len2 = max(dot(ab, ab), 0.000001);
	float t = clamp(dot(p - a, ab) / len2, 0.0, 1.0);
	return length(p - (a + ab * t));
}

'''
assert seg in s
s = s.replace(seg, "", 1)

anchor = "// 到 L 形路径的距离（在格坐标里算，单位=格）"
assert anchor in s
# Godot shader 要求先声明后使用：把 segment_dist 提到 lpath_dist 之前
s = s.replace(anchor, seg + anchor, 1)
p.write_text(s, encoding="utf-8")
print("segment_dist moved before use")