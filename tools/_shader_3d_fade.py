import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\shaders\psyche_graph_voxel.gdshader")
s = p.read_text(encoding="utf-8")

# ── 1. uniform：节点带屏幕坐标与深度；补 3D 相关参数 ──
old = '''uniform vec4 node_data[20];
uniform vec4 link_data[32];
uniform vec4 link_meta[32];
uniform int node_count = 0;
uniform int link_count = 0;'''
new = '''// node_data[i] = (sx, sy, dim, radius)         屏幕空间（已做俯视投影）
// node_depth[i] = (z, depth, kind, 0)            z 深度 / 0..1 远近
uniform vec4 node_data[20];
uniform vec4 node_depth[20];
// link_data[i] = (asx, asy, bsx, bsy)           端点屏幕坐标
// link_meta[i] = (type, width, corner, on)
uniform vec4 link_data[32];
uniform vec4 link_meta[32];
uniform int node_count = 0;
uniform int link_count = 0;'''
assert old in s
s = s.replace(old, new, 1)

# ── 2. 亮度整体压低：流光不要过亮 ──
s = s.replace('uniform float flow_speed : hint_range(0.0, 3.0) = 1.0;',
              'uniform float flow_speed : hint_range(0.0, 3.0) = 1.0;\n'
              'uniform float flow_gain : hint_range(0.0, 1.0) = 0.30;   // 流光强度上限（压低）\n'
              'uniform float depth_fade : hint_range(0.0, 1.0) = 0.55;   // 越远越暗')

# ── 3. 链路亮度：随深度衰减 + 流光收敛 ──
old3 = '''				int ty = int(lm.x + 0.5);
				vec3 lc = (ty < 0) ? core_color.rgb : dim_color(ty);
				col += lc * ink * weight * (0.55 + 0.35 * bv) * sm;
				// 流光：沿路径比例推进
				float total_len = max(1.0, distance(A, B));
				float along = clamp(distance(A, cellf) / total_len, 0.0, 1.0);
				float ph = fract(along - t * (0.28 + 0.5 * arousal) + float(i) * 0.11);
				float pulse = smoothstep(0.0, 0.05, ph) * (1.0 - smoothstep(0.05, 0.13, ph));
				flow = max(flow, ink * pulse * weight);'''
new3 = '''				int ty = int(lm.x + 0.5);
				vec3 lc = (ty < 0) ? core_color.rgb : dim_color(ty);
				// 深度衰减：用两端节点的平均 depth
				float dep = _link_depth(i);
				float fade = 1.0 - depth_fade * dep;
				col += lc * ink * weight * (0.40 + 0.26 * bv) * sm * fade;
				// 流光：沿路径比例推进，强度受 flow_gain 限制
				float total_len = max(1.0, distance(A, B));
				float along = clamp(distance(A, cellf) / total_len, 0.0, 1.0);
				float ph = fract(along - t * (0.20 + 0.34 * arousal) + float(i) * 0.11);
				float pulse = smoothstep(0.0, 0.06, ph) * (1.0 - smoothstep(0.06, 0.18, ph));
				flow = max(flow, ink * pulse * weight * fade);'''
assert old3 in s
s = s.replace(old3, new3, 1)

# ── 4. 节点：按深度调暗，并让远的节点更小（透视收缩）──
old4 = '''				int dty = int(nd.z + 0.5);
				vec3 nc = (dty < 0) ? core_color.rgb : dim_color(dty);
				float inner = (d < r * 0.55) ? 1.0 : 0.78;
				col = mix(col, nc * (0.55 + 0.55 * inner), ink * 0.95);
				col += nc * ink * inner * 0.35;
				float np = 0.5 + 0.5 * sin(t * (1.1 + 1.4 * arousal) + float(n) * 1.9);
				flow = max(flow, ink * np * 0.30);'''
new4 = '''				int dty = int(nd.z + 0.5);
				vec3 nc = (dty < 0) ? core_color.rgb : dim_color(dty);
				float dep_n = (_node_depth(n)).y;
				float nfade = 1.0 - depth_fade * dep_n;
				float inner = (d < r * 0.55) ? 1.0 : 0.78;
				col = mix(col, nc * (0.45 + 0.45 * inner) * nfade, ink * 0.92);
				col += nc * ink * inner * 0.18 * nfade;
				float np = 0.5 + 0.5 * sin(t * (0.9 + 1.1 * arousal) + float(n) * 1.9);
				flow = max(flow, ink * np * 0.16 * nfade);'''
assert old4 in s
s = s.replace(old4, new4, 1)

# ── 5. 节点半径：远的小一点 ──
old5 = '''				vec2 c = nd.xy * grid;
				float rad = max(0.55, nd.w * grid_cells * 1.05);'''
new5 = '''				vec2 c = nd.xy * grid;
				float persp = 1.0 - 0.42 * (_node_depth(n)).y;   // 远的收缩
				float rad = max(0.50, nd.w * grid_cells * 1.05 * persp);'''
assert old5 in s
s = s.replace(old5, new5, 1)

# ── 6. 最终合成：流光上限 + 整体压暗 ──
old6 = '''	// 流光加色
	col += mix(vec3(0.55, 0.50, 0.40), vec3(1.0, 0.92, 0.78), 0.35) * flow * 1.35;'''
new6 = '''	// 流光：加色但有硬上限，不允许过曝
	float fl = clamp(flow, 0.0, 1.0) * flow_gain;
	col += mix(vec3(0.42, 0.38, 0.30), vec3(0.92, 0.84, 0.70), 0.35) * fl;
	// 高光压缩：避免出现纯白亮点
	col = col / (1.0 + col * 0.35);'''
assert old6 in s
s = s.replace(old6, new6, 1)

# ── 7. 补两个查询函数（需要 node_depth 数组）──
anchor = "void fragment() {"
helper = '''float _link_depth(int i) {
	vec4 lm = link_meta[i];
	// 用链路序号映射到深度区间：防御层最远，核心最近
	return clamp(0.35 + 0.35 * lm.y, 0.0, 1.0);
}

vec4 _node_depth(int n) {
	return node_depth[n];
}

'''
assert anchor in s
s = s.replace(anchor, helper + anchor, 1)

p.write_text(s, encoding="utf-8")
print("shader: 3D depth fade + flow capped")