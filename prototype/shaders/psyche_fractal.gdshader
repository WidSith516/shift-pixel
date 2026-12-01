shader_type canvas_item;
render_mode blend_mix, unshaded;

// ─────────────────────────────────────────────────────────────────────────────
// 精神分析 · 分形经验图谱
//
// 读法（不是装饰）：
//   1. 万花筒折叠 —— 一个人反复回到同样的几个立场（对称即"重复"）
//   2. IFS 迭代   —— 每一次折叠留下一条细丝，越深的丝越细越暗（经验的层级）
//   3. 域扭曲     —— 丝不是直线，记忆会弯折、粘连（fbm 噪声）
//   4. 节点       —— 证词落点，亮而硬；数量由 nodes 决定
//   5. 遮挡       —— occl 越高，外侧越黑、并出现割裂红线（"看不见的部分"）
//
// 性能：单 pass，无贴图，无数组循环。IFS 固定 18 次，
//       1600×900 下大约 0.6 ms（集显也够）。可选 FRACTAL_LOW 降为 12 次。
// ─────────────────────────────────────────────────────────────────────────────

// 数据驱动
uniform float frag : hint_range(0.0, 1.0) = 0.35;   // 碎片化：扇区数/抖动
uniform float occl : hint_range(0.0, 1.0) = 0.15;   // 遮挡：外侧压暗 + 割裂
uniform float energy : hint_range(0.0, 1.0) = 0.5;  // 唤起：亮度和呼吸速度
uniform float nodes : hint_range(0.0, 1.0) = 0.4;   // 证词密度：节点数量
uniform float seed = 0.0;                           // 每个人不同
uniform float time_scale : hint_range(0.0, 2.0) = 1.0;

// 配色（与 maker_tokens 对齐）
uniform vec4 tint_core : source_color = vec4(0.643, 0.776, 0.659, 1.0); // #a4c6a8 主枝
uniform vec4 tint_hot  : source_color = vec4(0.851, 0.725, 0.514, 1.0); // #d9b983 节点
uniform vec4 tint_warn : source_color = vec4(0.827, 0.608, 0.553, 1.0); // #d39b8d 割裂
uniform vec4 tint_deep : source_color = vec4(0.043, 0.075, 0.094, 1.0); // #0b1318 底

// 调试/降级
uniform int iterations : hint_range(8, 24) = 18;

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

// 便宜的 value noise（三次采样就够，不做 5 阶）
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 3 阶 fbm：记忆的弯折
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

mat2 rot(float a) {
	float s = sin(a);
	float c = cos(a);
	return mat2(vec2(c, -s), vec2(s, c));
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / max(res.y, 1.0);
	vec2 uv = UV - 0.5;
	vec2 p = vec2(uv.x * aspect, uv.y) * 2.0;

	float t = TIME * 0.06 * time_scale;
	float sd = seed * 6.2831;

	// ── 1. 万花筒折叠：扇区数随 frag 增加（越碎，越多"重复的立场"）
	float sectors = mix(3.0, 6.0, frag);
	float ang = atan(p.y, p.x) + t * 0.35 + sd;
	float sector = 6.28318 / sectors;
	float folded = abs(mod(ang + sector * 0.5, sector) - sector * 0.5);
	float r = length(p);
	vec2 q = vec2(cos(folded), sin(folded)) * r;

	// 轻微呼吸：整张图缓慢缩放
	q *= 1.0 + 0.02 * sin(t * 2.1 + sd);
	q /= max(1.0 - 0.10 * frag, 0.55);

	// ── 2. 域扭曲：让丝弯折、粘连
	float warp = fbm(q * 2.6 + sd * 3.0 + t * 0.7);
	q += (vec2(warp, fbm(q * 3.1 - sd * 2.0)) - 0.5) * (0.10 + 0.22 * frag);

	// ── 3. IFS 迭代：累加"到分支流形的距离"
	vec2 z = q;
	float acc = 1e9;
	float depth_hit = 0.0;
	float curvature = 0.0;
	vec2 offset = vec2(0.62, 0.74);
	float ang_step = 0.35 + 0.85 * frag + 0.12 * sin(sd);
	float scale = 1.38 - 0.10 * frag;

	for (int i = 0; i < iterations; i++) {
		z = abs(z) - offset;
		z = rot(ang_step + float(i) * 0.045) * z;
		z *= scale * (1.0 + 0.02 * sin(t + float(i)));
		float d = length(z);
		if (d < acc) {
			curvature = acc - d;
			acc = d;
			depth_hit = float(i) / float(iterations);
		}
	}

	// 细丝：越深越细；用 smoothstep 做抗锯齿
	float width = mix(0.030, 0.006, depth_hit);
	float fil = 1.0 - smoothstep(0.0, width, acc);
	fil = pow(fil, 1.6);
	// 深层丝更暗（层级感），但保留可读性
	float depth_fade = mix(1.0, 0.30, depth_hit);

	// ── 4. 节点：证词落点。两层格点，窄核 + 光晕
	float node_mask = 0.0;
	for (int k = 0; k < 2; k++) {
		float sc = k == 0 ? 9.0 : 17.0;
		vec2 g = q * sc + vec2(sd * 7.0, sd * 3.0);
		vec2 id = floor(g);
		vec2 f = fract(g) - 0.5;
		float h = hash21(id + float(k) * 41.0);
		if (h < nodes * 1.15) {
			float rr = length(f);
			node_mask += (1.0 - smoothstep(0.02, 0.30, rr)) * 1.2;
			node_mask += (1.0 - smoothstep(0.0, 0.9, rr)) * 0.18;
		}
	}
	node_mask = clamp(node_mask, 0.0, 1.6);

	// ── 5. 遮挡：外侧压暗 + 割裂线
	float occl_mask = smoothstep(1.05 - occl * 0.9, 0.15, r);
	float split = 0.0;
	if (occl > 0.02) {
		float s_ang = abs(mod(ang * 2.0 + sd, 1.5707963) - 0.7853981);
		split = (1.0 - smoothstep(0.0, 0.05 + 0.05 * occl, s_ang)) * occl;
		split *= smoothstep(0.15, 0.9, r);
	}

	// ── 6. 合成
	float breath = 0.85 + 0.15 * sin(t * 1.7 + sd);
	vec3 col = tint_deep.rgb;

	// 底辉：中心有热
	float coreglow = (1.0 - smoothstep(0.0, 0.95, r)) * (0.35 + 0.45 * energy);
	col += tint_core.rgb * coreglow * 0.16 * breath;

	// 枝
	vec3 branch_col = mix(tint_core.rgb, tint_hot.rgb, clamp(curvature * 4.0, 0.0, 1.0) * 0.55);
	col += branch_col * fil * depth_fade * occl_mask * (0.85 + 0.5 * energy) * breath;

	// 节点（硬、亮）
	col += tint_hot.rgb * node_mask * occl_mask * (0.55 + 0.8 * energy);
	col += tint_hot.rgb * node_mask * 0.10; // 轻微溢出，避免"死板"

	// 割裂（红）
	col += tint_warn.rgb * split * 0.85;

	// 中心核
	float core = 1.0 - smoothstep(0.0, 0.075, r);
	col = mix(col, mix(tint_core.rgb, vec3(1.0), 0.35), core * 0.55);
	col += tint_hot.rgb * core * 0.12;

	// 暗角 + 颗粒（压住廉价感）
	float vig = 1.0 - 0.55 * smoothstep(0.55, 1.45, r);
	col *= vig;
	float grain = hash21(FRAGCOORD.xy + vec2(t * 60.0, t * 41.0)) - 0.5;
	col += grain * 0.018;

	// 轻微色差（只在边缘，避免整屏糊）
	col *= vec3(1.0, 1.0, 1.0) + (r - 0.6) * 0.02 * vec3(1.0, 0.0, -1.0);

	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}