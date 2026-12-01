shader_type canvas_item;
render_mode blend_mix, unshaded;

// ═══════════════════════════════════════════════════════════════════════════
// 精神图谱 · 体素渲染器（只负责"画"，不负责"生成"）
//
// 结构由 psyche_graph_spec.gd 的规则算出来，这里只把它栅格化成体素：
//   node_data[i]  = (x, y, dim, radius)        x/y 归一化 0..1
//   link_data[i]  = (ax, ay, bx, by)           端点归一化
//   link_meta[i]  = (type, width, corner, on)  corner 1=先横后竖
//
// 体素化：整格一个平色 + 格内三面假挤出 + 格缝。
// 三层叠加：远=链路回声、中=链路主层、近=节点层（按语义分层，不是随便叠）。
// ═══════════════════════════════════════════════════════════════════════════

uniform vec4 dim_memory  = vec4(0.533, 0.408, 0.263, 1.0);   // #886843
uniform vec4 dim_defense = vec4(0.263, 0.463, 0.533, 1.0);   // #437688
uniform vec4 dim_impulse = vec4(0.561, 0.275, 0.420, 1.0);   // #8f466b
uniform vec4 dim_relation= vec4(0.267, 0.506, 0.247, 1.0);   // #44813f
uniform vec4 core_color  = vec4(0.78, 0.76, 0.68, 1.0);

// node_data[i] = (sx, sy, dim, radius)         屏幕空间（已做俯视投影）
// node_depth[i] = (z, depth, kind, 0)            z 深度 / 0..1 远近
uniform vec4 node_data[20];
uniform vec4 node_depth[20];
// link_data[i] = (asx, asy, bsx, bsy)           端点屏幕坐标
// link_meta[i] = (type, width, corner, on)
uniform vec4 link_data[32];
uniform vec4 link_meta[32];
uniform int node_count = 0;
uniform int link_count = 0;

uniform float grid_cells : hint_range(10.0, 48.0) = 26.0;
uniform float growth : hint_range(0.0, 1.0) = 1.0;
uniform float arousal : hint_range(0.0, 1.0) = 0.5;
uniform float depth_mix : hint_range(0.0, 1.0) = 0.55;
uniform float flow_speed : hint_range(0.0, 3.0) = 1.0;
uniform float flow_gain : hint_range(0.0, 1.0) = 0.30;   // 流光强度上限（压低）
uniform float depth_fade : hint_range(0.0, 1.0) = 0.55;   // 越远越暗
uniform float seed = 0.0;

vec3 dim_color(int d) {
	if (d == 0) return dim_memory.rgb;
	if (d == 1) return dim_defense.rgb;
	if (d == 2) return dim_impulse.rgb;
	return dim_relation.rgb;
}

// 格内三面挤出
float bevel(vec2 f) {
	float top = 1.0 + 0.28 * smoothstep(0.52, 0.98, f.y);
	float side = 1.0 - 0.32 * smoothstep(0.40, 1.0, abs(f.x - 0.5) * 2.0);
	return top * side;
}

float seam(vec2 f) {
	return smoothstep(0.455, 0.5, max(abs(f.x - 0.5), abs(f.y - 0.5)));
}

float segment_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float len2 = max(dot(ab, ab), 0.000001);
	float t = clamp(dot(p - a, ab) / len2, 0.0, 1.0);
	return length(p - (a + ab * t));
}

// 到 L 形路径的距离（在格坐标里算，单位=格）
float lpath_dist(vec2 c, vec2 a, vec2 b, float corner) {
	// corner=1：先横后竖，拐点 (b.x, a.y)；corner=0：先竖后横，拐点 (a.x, b.y)
	vec2 k = (corner > 0.5) ? vec2(b.x, a.y) : vec2(a.x, b.y);
	float d1 = segment_dist(c, a, k);
	float d2 = segment_dist(c, k, b);
	return min(d1, d2);
}

float _link_depth(int i) {
	vec4 lm = link_meta[i];
	// 用链路序号映射到深度区间：防御层最远，核心最近
	return clamp(0.35 + 0.35 * lm.y, 0.0, 1.0);
}

vec4 _node_depth(int n) {
	return node_depth[n];
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / max(res.y, 1.0);
	vec2 grid = vec2(grid_cells, max(8.0, floor(grid_cells / aspect)));
	vec2 gpos = UV * grid;
	vec2 cell = floor(gpos);
	vec2 f = fract(gpos);

	float t = TIME * flow_speed;
	float bv = bevel(f);
	float sm = 1.0 - seam(f);

	// ── 三层：远(链路回声) / 中(链路主层) / 近(节点层) ──────────────
	vec3 col = vec3(0.012, 0.017, 0.021);
	float flow = 0.0;

	// 远层：链路整体按 0.9 缩放，暗、细
	float far_scale = 0.90 + 0.10 * depth_mix;
	// 中层：正常
	// 近层：节点按 1.0，稍大
	vec2 cellf = cell + vec2(0.5);

	for (int pass_i = 0; pass_i < 3; pass_i++) {
		float lscale = (pass_i == 0) ? far_scale : 1.0;
		float weight = (pass_i == 0) ? 0.42 : ((pass_i == 1) ? 1.0 : 0.0);
		float node_w = (pass_i == 2) ? 1.0 : 0.0;

		// 链路层（pass 0/1）
		if (weight > 0.0) {
			for (int i = 0; i < 32; i++) {
				if (i >= link_count) break;
				vec4 ld = link_data[i];
				vec4 lm = link_meta[i];
				if (lm.w < 0.5) continue;
				// 生长：按链路序逐步出现
				float appear = clamp(growth * 1.7 - float(i) * 0.045, 0.0, 1.0);
				if (appear <= 0.001) continue;

				vec2 A = ld.xy * grid * lscale;
				vec2 B = ld.zw * grid * lscale;
				float dist = lpath_dist(cellf, A, B, lm.z);
				float halfw = max(0.42, lm.y * (2.2 + 1.1 * arousal)) * 0.5;
				// 生长时只画到 appear 比例
				vec2 mid = mix(A, B, appear);
				float d = min(lpath_dist(cellf, A, mid, lm.z), dist);
				float ink = 1.0 - smoothstep(halfw - 0.25, halfw + 0.25, dist * mix(1.0, 1.0, appear));
				if (appear < 0.999) {
					ink = 1.0 - smoothstep(halfw - 0.25, halfw + 0.25,
						lpath_dist(cellf, A, mid, lm.z));
				}
				if (ink <= 0.0) continue;

				int ty = int(lm.x + 0.5);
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
				flow = max(flow, ink * pulse * weight * fade);
			}
		}

		// 节点层（pass 2）
		if (node_w > 0.0) {
			for (int n = 0; n < 20; n++) {
				if (n >= node_count) break;
				vec4 nd = node_data[n];
				vec2 c = nd.xy * grid;
				float persp = 1.0 - 0.42 * (_node_depth(n)).y;   // 远的收缩
				float rad = max(0.50, nd.w * grid_cells * 1.05 * persp);
				float appear_n = clamp(growth * 2.3 - float(n) * 0.05, 0.0, 1.0);
				if (appear_n <= 0.0) continue;
				float r = rad * appear_n;
				float d = max(abs(cellf.x - c.x), abs(cellf.y - c.y));
				float ink = 1.0 - smoothstep(r - 0.35, r + 0.35, d);
				if (ink <= 0.0) continue;
				int dty = int(nd.z + 0.5);
				vec3 nc = (dty < 0) ? core_color.rgb : dim_color(dty);
				float dep_n = (_node_depth(n)).y;
				float nfade = 1.0 - depth_fade * dep_n;
				float inner = (d < r * 0.55) ? 1.0 : 0.78;
				col = mix(col, nc * (0.45 + 0.45 * inner) * nfade, ink * 0.92);
				col += nc * ink * inner * 0.18 * nfade;
				float np = 0.5 + 0.5 * sin(t * (0.9 + 1.1 * arousal) + float(n) * 1.9);
				flow = max(flow, ink * np * 0.16 * nfade);
			}
		}
	}

	// 流光：加色但有硬上限，不允许过曝
	float fl = clamp(flow, 0.0, 1.0) * flow_gain;
	col += mix(vec3(0.42, 0.38, 0.30), vec3(0.92, 0.84, 0.70), 0.35) * fl;
	// 高光压缩：避免出现纯白亮点
	col = col / (1.0 + col * 0.35);

	// 暗角
	vec2 q = UV - 0.5;
	col *= 1.0 - 0.5 * smoothstep(0.42, 0.78, length(q));

	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}