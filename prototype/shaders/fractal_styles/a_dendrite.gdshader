shader_type canvas_item;
render_mode blend_mix, unshaded;

// ═══════════════════════════════════════════════════════════════════════
// 候选 A · 枝丝（Dendrite）—— 当前基线，但体素化
//
// 概念：IFS 折叠出的细丝，按 18px 网格量化成体素，每格一个平色，
//       再用格内坐标假造一次挤出（左上亮、右下暗）。
// 读法：越深的枝越细越暗；节点是证词落点。
// ═══════════════════════════════════════════════════════════════════════

uniform float frag : hint_range(0.0, 1.0) = 0.35;
uniform float occl : hint_range(0.0, 1.0) = 0.15;
uniform float energy : hint_range(0.0, 1.0) = 0.5;
uniform float nodes : hint_range(0.0, 1.0) = 0.4;
uniform float seed = 0.0;
uniform float voxel_px : hint_range(6.0, 40.0) = 18.0;
uniform vec4 tint_core : source_color = vec4(0.643, 0.776, 0.659, 1.0);
uniform vec4 tint_hot : source_color = vec4(0.851, 0.725, 0.514, 1.0);
uniform vec4 tint_warn : source_color = vec4(0.827, 0.608, 0.553, 1.0);
uniform vec4 tint_deep : source_color = vec4(0.043, 0.075, 0.094, 1.0);

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
mat2 rot(float a) { float s = sin(a); float c = cos(a); return mat2(vec2(c, -s), vec2(s, c)); }

// 在归一化坐标里算"到枝的距离"
float dendrite(vec2 p, out float depth) {
	float sd = seed * 6.2831;
	float sectors = mix(3.0, 6.0, frag);
	float ang = atan(p.y, p.x);
	float sector = 6.28318 / sectors;
	float folded = abs(mod(ang + sector * 0.5, sector) - sector * 0.5);
	vec2 q = vec2(cos(folded), sin(folded)) * length(p);
	q *= 1.0 + 0.02 * sin(TIME * 0.13 + sd);
	vec2 z = q;
	float acc = 1e9;
	depth = 0.0;
	float step_a = 0.35 + 0.85 * frag;
	float scale = 1.38 - 0.10 * frag;
	for (int i = 0; i < 16; i++) {
		z = abs(z) - vec2(0.62, 0.74);
		z = rot(step_a + float(i) * 0.045) * z;
		z *= scale;
		float d = length(z);
		if (d < acc) { acc = d; depth = float(i) / 16.0; }
	}
	return acc;
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / max(res.y, 1.0);
	vec2 grid = res / voxel_px;
	vec2 cell = floor(UV * grid);
	vec2 f = fract(UV * grid);
	// 体素：整格取一个值（这就是"体素化"的关键）
	vec2 cuv = (cell + 0.5) / grid;
	vec2 p = vec2((cuv.x - 0.5) * aspect, cuv.y - 0.5) * 2.0;

	float depth;
	float d = dendrite(p, depth);
	float width = mix(0.055, 0.020, depth);
	float fil = 1.0 - smoothstep(0.0, width, d);
	fil = pow(fil, 1.5);

	// 假挤出：格内位置决定三个面的亮度
	float ex = 1.0 - 0.22 * smoothstep(0.5, 1.0, abs(f.x - 0.5));
	float ey = 1.0 - 0.28 * smoothstep(0.5, 1.0, abs(f.y - 0.5));
	float bevel = ex * ey;
	float top = smoothstep(0.55, 0.95, f.y) * 0.18;
	float side = smoothstep(0.5, 1.0, abs(f.x - 0.5)) * 0.22;

	// 节点：格点上的证词
	vec2 nd = floor(cuv * 11.0 + seed * 17.0);
	float h = hash21(nd);
	float spark = (h < nodes * 0.55) ? 1.0 : 0.0;
	spark *= (1.0 - smoothstep(0.0, 0.55, length(fract(cuv * 11.0) - 0.5)));

	float occl_mask = smoothstep(1.05 - occl * 0.9, 0.12, length(p));
	float split = 0.0;
	if (occl > 0.02) {
		float a = atan(p.y, p.x) * 2.0 + seed;
		split = (1.0 - smoothstep(0.0, 0.045 + 0.05 * occl, abs(mod(a, 1.5708) - 0.7854))) * occl;
	}

	vec3 col = tint_deep.rgb;
	col += tint_core.rgb * fil * (1.0 - depth * 0.65) * occl_mask * (0.9 + 0.4 * energy) * bevel;
	col += tint_hot.rgb * spark * occl_mask * (0.6 + 0.7 * energy) * bevel;
	col += tint_warn.rgb * split * 0.8 * bevel;
	col += tint_core.rgb * (1.0 - smoothstep(0.0, 0.5, length(p))) * 0.22 * bevel;

	// 体素缝：格边压暗，明确"这是一格一格"
	float seam = smoothstep(0.46, 0.5, max(abs(f.x - 0.5), abs(f.y - 0.5)));
	col *= 1.0 - seam * 0.45;
	col *= 1.0 + top - side * 0.6;

	float vig = 1.0 - 0.5 * smoothstep(0.5, 1.4, length(p));
	col *= vig;
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}