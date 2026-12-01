shader_type canvas_item;
render_mode blend_mix, unshaded;

// ═══════════════════════════════════════════════════════════════════════
// 候选 B · 晶格（Lattice）—— 三维投影的干涉条纹，体素高度图
//
// 概念：两组斜向平面波干涉，按高度量化成阶梯，每阶一个体素层。
//       像"经验房间"的剖面：层与层之间是可数的高度差，不是连续渐变。
// 读法：亮阶=已经说出口的部分；暗阶=还压着的部分。
//       occl 越高，最高的几阶被截断（"够不到"）。
// ═══════════════════════════════════════════════════════════════════════

uniform float frag : hint_range(0.0, 1.0) = 0.35;
uniform float occl : hint_range(0.0, 1.0) = 0.15;
uniform float energy : hint_range(0.0, 1.0) = 0.5;
uniform float nodes : hint_range(0.0, 1.0) = 0.4;
uniform float seed = 0.0;
uniform float voxel_px : hint_range(6.0, 40.0) = 16.0;
uniform vec4 tint_core : source_color = vec4(0.643, 0.776, 0.659, 1.0);
uniform vec4 tint_hot : source_color = vec4(0.851, 0.725, 0.514, 1.0);
uniform vec4 tint_warn : source_color = vec4(0.827, 0.608, 0.553, 1.0);
uniform vec4 tint_deep : source_color = vec4(0.043, 0.075, 0.094, 1.0);

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x),
		mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / max(res.y, 1.0);
	vec2 grid = res / voxel_px;
	vec2 cell = floor(UV * grid);
	vec2 f = fract(UV * grid);
	vec2 cuv = (cell + 0.5) / grid;
	vec2 p = vec2((cuv.x - 0.5) * aspect, cuv.y - 0.5) * 2.0;

	float sd = seed * 6.2831;
	float t = TIME * 0.10;
	float a1 = 0.9 + 0.5 * sin(sd);
	float a2 = 2.1 + 0.7 * cos(sd);
	float h = sin(dot(p, vec2(cos(a1), sin(a1))) * (7.0 + 4.0 * frag) + t)
		+ sin(dot(p, vec2(cos(a2), sin(a2))) * (9.5 + 5.0 * frag) - t * 1.3);
	h = h * 0.25 + 0.5;
	h += vnoise(p * 3.0 + sd) * 0.12 - 0.06;

	// 阶梯量化：这就是"体素层"
	float steps = mix(6.0, 11.0, frag);
	float level = floor(h * steps) / steps;
	float frac_up = fract(h * steps);

	// 遮挡：截断高阶层
	float cap = 1.0 - occl * 0.75;
	float visible = smoothstep(cap + 0.06, cap - 0.06, level);

	// 每层的横向明暗（越高的层越暖）
	vec3 layer_col = mix(tint_core.rgb, tint_hot.rgb, clamp(level * 1.4 - 0.25, 0.0, 1.0));
	layer_col = mix(tint_deep.rgb * 1.05, layer_col * 0.62, smoothstep(0.05, 0.45, level));

	// 阶沿：量化边界处亮一条（可读的"台阶"）
	float edge = smoothstep(0.86, 1.0, frac_up) * (1.0 - smoothstep(0.0, 0.06, frac_up));

	float ex = 1.0 - 0.20 * smoothstep(0.5, 1.0, abs(f.x - 0.5));
	float ey = 1.0 - 0.26 * smoothstep(0.5, 1.0, abs(f.y - 0.5));
	float bevel = ex * ey;

	// 节点：柱状高亮，像"标记过的楼层"
	float spark = 0.0;
	vec2 nd = floor(cuv * vec2(13.0, 9.0) + sd * 5.0);
	if (hash21(nd) < nodes * 0.5) {
		spark = smoothstep(0.5, 0.95, f.y) * smoothstep(0.5, 0.05, f.x);
	}

	vec3 col = mix(tint_deep.rgb, layer_col, visible);
	col += tint_hot.rgb * edge * visible * (0.24 + 0.34 * energy) * bevel;
	col += tint_hot.rgb * spark * (0.34 + 0.55 * energy);
	col += tint_warn.rgb * (1.0 - visible) * 0.10;

	float seam = smoothstep(0.46, 0.5, max(abs(f.x - 0.5), abs(f.y - 0.5)));
	col *= 1.0 - seam * 0.5;
	col *= bevel;
	col *= 1.0 - 0.62 * smoothstep(0.42, 1.32, length(p));
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}