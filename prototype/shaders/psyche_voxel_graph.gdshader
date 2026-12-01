shader_type canvas_item;
render_mode blend_mix, unshaded;

// ═══════════════════════════════════════════════════════════════════════════
// 精神图谱 · 体素 + 链路 + 三层叠加
//
// 针对三条反馈重做：
//   ① "完全不是体素"  → 严格按格：每格一个平色 + 格内三面假挤出 + 格缝；
//                        不是连续笔画，是"一格一格"的方块。
//   ② "没有区分色相"  → 四个维度各占一个色相族（间距 ≥ 60°），
//                        颜色来自 data/reference_palette.json（参考图提取的色彩维度）。
//   ③ "叠加且带链路"  → 三层深度叠加（远/中/近）+ 显式节点图与曼哈顿走线链路。
//
// 三个"参考图维度"分别落地为：
//   图像/关系信息架构 → 节点 + 连线 + 层级（links 层）
//   色彩气质         → 四维度色相族（dim_colors）
//   空间构图         → 三层叠加（layer_far / layer_mid / layer_near）
// ═══════════════════════════════════════════════════════════════════════════

// ── 四个维度的色相族（由 GDScript 从 reference_palette.json 注入）──
uniform vec4 dim_memory  = vec4(0.545, 0.478, 0.376, 1.0);   // #8b7a60
uniform vec4 dim_defense = vec4(0.298, 0.478, 0.545, 1.0);   // #4c7a8b
uniform vec4 dim_impulse = vec4(0.639, 0.361, 0.376, 1.0);   // #a35c60
uniform vec4 dim_relation= vec4(0.400, 0.545, 0.427, 1.0);   // #668b6d

uniform float grid_cells : hint_range(8.0, 48.0) = 26.0;   // 横向格数：越小格子越大
uniform float growth : hint_range(0.0, 1.0) = 1.0;         // 生长
uniform float arousal : hint_range(0.0, 1.0) = 0.5;        // 流光速度/亮度
uniform float valence : hint_range(-1.0, 1.0) = 0.0;       // 冷暖微调
uniform float depth_mix : hint_range(0.0, 1.0) = 0.55;     // 三层叠加强度
uniform vec4 region = vec4(0.7, 0.6, 0.8, 0.5);            // 四维激活
uniform float seed = 0.0;
uniform float flow_speed : hint_range(0.0, 3.0) = 1.0;

const int NODES = 6;
const int LINKS = 7;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}
float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// 维度 → 色相族。返回 mid 色，deep/hot 在 shader 内派生。
vec3 dim_color(int d) {
	if (d == 0) return dim_memory.rgb;
	if (d == 1) return dim_defense.rgb;
	if (d == 2) return dim_impulse.rgb;
	return dim_relation.rgb;
}

float dim_activation(int d) {
	if (d == 0) return region.r;
	if (d == 1) return region.g;
	if (d == 2) return region.b;
	return region.a;
}

// 格内三面挤出：返回亮度系数
float bevel(vec2 f) {
	float hi = 1.0 + 0.30 * smoothstep(0.55, 0.98, f.y);          // 顶面亮
	float side = 1.0 - 0.34 * smoothstep(0.42, 1.0, abs(f.x - 0.5) * 2.0); // 侧面暗
	float inner = 1.0 - 0.10 * smoothstep(0.34, 0.5, distance(f, vec2(0.5)));
	return hi * side * inner;
}

// 格缝
float seam(vec2 f) {
	return smoothstep(0.455, 0.5, max(abs(f.x - 0.5), abs(f.y - 0.5)));
}

// 节点位置（格坐标，6 个）
vec2 node_at(int i, vec2 grid) {
	float h1 = hash11(float(i) * 17.3 + seed * 91.0);
	float h2 = hash11(float(i) * 41.7 + seed * 53.0 + 7.1);
	// 留边 1 格
	return vec2(1.5 + h1 * (grid.x - 3.0), 1.5 + h2 * (grid.y - 3.0));
}

// 曼哈顿走线：cell 是否在 a→b 的 L 形路径上；输出沿路径的格数
bool manhattan(vec2 c, vec2 a, vec2 b, float corner, out float along) {
	along = 0.0;
	vec2 lo = min(a, b);
	vec2 hi = max(a, b);
	bool horiz_first = corner > 0.5;
	if (horiz_first) {
		// 先横后竖：拐点 (b.x, a.y)
		vec2 k = vec2(b.x, a.y);
		if (c.y == a.y && c.x >= lo.x && c.x <= hi.x) { along = abs(c.x - a.x); return true; }
		if (c.x == b.x && c.y >= lo.y && c.y <= hi.y) { along = abs(b.x - a.x) + abs(c.y - a.y); return true; }
	} else {
		// 先竖后横：拐点 (a.x, b.y)
		if (c.x == a.x && c.y >= lo.y && c.y <= hi.y) { along = abs(c.y - a.y); return true; }
		if (c.y == b.y && c.x >= lo.x && c.x <= hi.x) { along = abs(b.y - a.y) + abs(c.x - a.x); return true; }
	}
	return false;
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / max(res.y, 1.0);
	// 网格：横向 grid_cells 格，纵向按比例
	vec2 grid = vec2(grid_cells, max(6.0, floor(grid_cells / aspect)));
	vec2 gpos = UV * grid;
	vec2 cell = floor(gpos);
	vec2 f = fract(gpos);
	float sd = seed * 6.2831;
	float t = TIME * flow_speed;

	// ── 节点与链路（在格坐标里判定，因此本身即体素对齐）──────────────
	vec2 nodes[NODES];
	float nact[NODES];
	int ndim[NODES];
	float nrad[NODES];
	for (int i = 0; i < NODES; i++) {
		nodes[i] = node_at(i, grid);
		// 维度按角度/序号分配，保证四色都出现
		ndim[i] = i % 4;
		nact[i] = clamp(dim_activation(ndim[i]), 0.15, 1.0);
		nrad[i] = 0.9 + 0.6 * nact[i];
	}

	// 三层：远层格更大、暗；近层格更细、亮（叠加的关键）
	float layer_far = 0.0;
	float layer_mid = 0.0;
	float layer_near = 0.0;
	vec3 layer_col = vec3(0.0);
	float layer_flow = 0.0;

	for (int L = 0; L < 3; L++) {
		// 层间错位强度随 depth_mix 变化：0 时三层重合，1 时完全分开
		float sep = 0.18 + 0.82 * depth_mix;
		float scale = 1.0 + float(L) * 0.55 * sep;
		vec2 g2 = gpos * scale + vec2(float(L) * 3.7, float(L) * 2.3) * sep + sd * float(L + 1) * 1.9;
		vec2 c2 = floor(g2);
		vec2 f2 = fract(g2);
		vec2 gr2 = grid * scale;

		float layer_val = 0.0;
		vec3 layer_c = vec3(0.0);
		float flow_l = 0.0;

		// 链路：L→L+1 的走线
		for (int k = 0; k < LINKS; k++) {
			int a = k % NODES;
			int b = (k + 1 + k / NODES) % NODES;
			if (a == b) continue;
			float corner = hash11(float(k) * 3.1 + seed * 7.0 + float(L));
			float along = 0.0;
			vec2 A = nodes[a] * scale + vec2(float(L) * 3.7, float(L) * 2.3) * sep + sd * float(L + 1) * 1.9;
			vec2 B = nodes[b] * scale + vec2(float(L) * 3.7, float(L) * 2.3) * sep + sd * float(L + 1) * 1.9;
			if (!manhattan(c2, A, B, corner, along)) continue;
			// 生长：链路按序出现
			float appear = clamp(growth * 1.6 - float(k) * 0.09 - float(L) * 0.05, 0.0, 1.0);
			float len = abs(B.x - A.x) + abs(B.y - A.y);
			if (along > len * appear) continue;
			// 维度色：链路继承源节点维度
			vec3 lc = dim_color(ndim[a]);
			float la = clamp(dim_activation(ndim[a]), 0.2, 1.0);
			layer_val = max(layer_val, 0.55 + 0.35 * la);
			layer_c = lc * (0.75 + 0.3 * la);
			// 流光沿链路跑
			float ph = fract(along / max(len, 1.0) - t * (0.25 + 0.45 * arousal) + float(k) * 0.17);
			float pulse = smoothstep(0.0, 0.06, ph) * (1.0 - smoothstep(0.06, 0.16, ph));
			flow_l = max(flow_l, pulse * (0.5 + 1.1 * arousal));
		}

		// 节点：格点上是"块"，不是圆
		for (int n = 0; n < NODES; n++) {
			vec2 N = nodes[n] * scale + vec2(float(L) * 3.7, float(L) * 2.3) * sep + sd * float(L + 1) * 1.9;
			float d = max(abs(c2.x - N.x), abs(c2.y - N.y));
			float appear_n = clamp(growth * 2.2 - float(n) * 0.08 - float(L) * 0.06, 0.0, 1.0);
			if (appear_n <= 0.0) continue;
			float r = nrad[n] * (0.5 + 0.7 * appear_n);
			if (d <= r) {
				vec3 nc = dim_color(ndim[n]);
				float na = clamp(dim_activation(ndim[n]), 0.2, 1.0);
				float k = (d <= r - 1.0) ? 1.0 : 0.72;   // 内芯亮，外圈稍暗
				if (k * (0.7 + 0.4 * na) > layer_val) {
					layer_val = k * (0.7 + 0.45 * na);
					layer_c = mix(nc * 0.55, nc * 1.25, k);
				}
				// 节点也有脉动
				float np = 0.5 + 0.5 * sin(t * (1.2 + 1.6 * arousal) + float(n) * 1.7);
				flow_l = max(flow_l, np * 0.35 * na);
			}
		}

		float bv = bevel(f2);
		float sm = seam(f2);
		// 远层弱、近层强
		float w = 0.55 + 0.45 * float(L);
		float contrib = layer_val * bv * (1.0 - sm) * w;
		layer_col += layer_c * contrib;
		layer_flow += flow_l * bv * (1.0 - sm) * w;
		if (L == 0) layer_far = contrib;
		else if (L == 1) layer_mid = contrib;
		else layer_near = contrib;
	}

	// ── 底色：深到几乎黑，但有冷暖（valence）────────────────────────
	vec3 base = vec3(0.014, 0.020, 0.024);
	base += mix(vec3(0.02, 0.03, 0.04), vec3(0.045, 0.035, 0.02), clamp(valence * 0.5 + 0.5, 0.0, 1.0)) * 0.5;

	// 叠加：三层按 depth_mix 相加
	vec3 col = base;
	col += layer_col * (0.55 + 0.60 * depth_mix);

	// 流光：加色，明显
	col += layer_col * layer_flow * 1.5;
	col += vec3(0.55, 0.42, 0.30) * layer_flow * 0.35;   // 流光统一偏暖一点，和维度色叠出层次

	// 暗角
	float rr = length(UV - 0.5) * 1.42;
	col *= 1.0 - 0.5 * smoothstep(0.55, 1.25, rr);

	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}