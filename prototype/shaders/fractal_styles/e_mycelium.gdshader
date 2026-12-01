shader_type canvas_item;
render_mode blend_mix, unshaded;

// ═══════════════════════════════════════════════════════════════════════
// 候选 E · 菌丝（Mycelium）—— 弥漫生长的连通体，体素阈值化
//
// 概念：三组不同频率的 fbm 相乘，取等值线（isoline）得到"菌丝"，
//       再对连通度做阈值化。阈值以上的体素是实体，以下是空气。
// 读法：连成一整片的=认同的自我叙事；孤立的碎点=不肯承认的部分。
//       碎片化越高，连通体被切得越碎。
// ═══════════════════════════════════════════════════════════════════════

uniform float frag : hint_range(0.0, 1.0) = 0.35;
uniform float occl : hint_range(0.0, 1.0) = 0.15;
uniform float energy : hint_range(0.0, 1.0) = 0.5;
uniform float nodes : hint_range(0.0, 1.0) = 0.4;
uniform float seed = 0.0;
uniform float voxel_px : hint_range(6.0, 40.0) = 13.0;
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
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p = p * 2.11 + vec2(7.3, 13.1); a *= 0.5; }
	return v;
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

	// 三层域扭曲后的 fbm，相乘得到"网络"
	vec2 q = p * (1.9 + 0.4 * sin(sd)) + vec2(sd * 5.0, -sd * 3.0);
	vec2 warp = vec2(fbm(q + 1.7), fbm(q + vec2(9.2, 4.4))) - 0.5;
	q += warp * (0.35 + 0.5 * frag);

	float a = fbm(q * 2.3 + TIME * 0.03);
	float b = fbm(q * 4.1 - 2.7);
	float c = fbm(q * 7.9 + 5.1);
	float net = a * b * 2.6 + c * 0.35;

	// 阈值化：碎片化越高阈值越高（连通体被切碎）
	float thr = mix(0.28, 0.60, frag);
	float mass = smoothstep(thr - 0.06, thr + 0.06, net);

	// 等值线：网络细边
	float iso = 1.0 - smoothstep(0.0, 0.045, abs(net - thr));

	// 遮挡：中心保留、外侧清空（"够不到的地方"）
	float keep = smoothstep(1.15 - occl * 0.75, 0.25, length(p));
	mass *= keep;

	// 高度：用 net 做假高度，越厚越亮（体素的"厚度"感）
	float thick = clamp((net - thr) * 3.0, 0.0, 1.0);
	vec3 body = mix(tint_core.rgb * 0.35, tint_core.rgb * 0.95, thick);
	body = mix(body, tint_hot.rgb * 0.85, smoothstep(0.75, 1.0, thick) * 0.55);

	// 节点：孢子点
	float spark = 0.0;
	vec2 nd = floor(cuv * vec2(19.0, 13.0) + sd * 3.0);
	if (hash21(nd) < nodes * 0.28) {
		spark = (1.0 - smoothstep(0.0, 0.30, length(f - 0.5))) * keep;
	}

	float ex = 1.0 - 0.16 * smoothstep(0.5, 1.0, abs(f.x - 0.5));
	float ey = 1.0 - 0.22 * smoothstep(0.5, 1.0, abs(f.y - 0.5));
	float bevel = ex * ey;

	vec3 col = tint_deep.rgb;
	col = mix(col, body, mass * bevel);
	col += tint_hot.rgb * iso * mass * (0.30 + 0.35 * energy) * bevel;
	col += tint_hot.rgb * spark * (0.55 + 0.8 * energy);
	col += tint_warn.rgb * (1.0 - keep) * mass * 0.12;

	float seam = smoothstep(0.47, 0.5, max(abs(f.x - 0.5), abs(f.y - 0.5)));
	col *= 1.0 - seam * 0.42;
	col *= 1.0 - 0.45 * smoothstep(0.55, 1.45, length(p));
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}