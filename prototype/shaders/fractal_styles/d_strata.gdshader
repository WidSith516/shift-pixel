shader_type canvas_item;
render_mode blend_mix, unshaded;

// ═══════════════════════════════════════════════════════════════════════
// 候选 D · 地层（Strata）—— 水平沉积 + 侵蚀，体素柱状图
//
// 概念：每一列体素有一个"地层高度"，由低频噪声决定；层与层之间有颜色带。
//       风化的裂口把某些层切断，露出更深的层。
// 读法：一条条水平带=不同时期形成的说法；裂口=记不清/被抹掉的部分。
//       这是最"安静"的一个候选，适合长时间盯着看。
// ═══════════════════════════════════════════════════════════════════════

uniform float frag : hint_range(0.0, 1.0) = 0.35;
uniform float occl : hint_range(0.0, 1.0) = 0.15;
uniform float energy : hint_range(0.0, 1.0) = 0.5;
uniform float nodes : hint_range(0.0, 1.0) = 0.4;
uniform float seed = 0.0;
uniform float voxel_px : hint_range(6.0, 40.0) = 14.0;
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
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p = p * 2.07 + vec2(11.3, 5.7); a *= 0.5; }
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

	// 地层高度：低频噪声 + 缓慢呼吸
	float terrain = fbm(vec2(p.x * 1.6 + sd, sd * 2.0)) * 0.55
		+ fbm(vec2(p.x * 3.4 - sd, 3.1)) * 0.25;
	terrain += 0.02 * sin(TIME * 0.25 + p.x * 2.0);
	float top = mix(0.15, 0.85, terrain);
	top = mix(top, 0.5, occl * 0.45);          // 遮挡：整体压低、变平

	// 层：把高度切成 N 条带
	float bands = mix(5.0, 9.0, frag);
	float y = (p.y * 0.5 + 0.5);               // 0 底部 -> 1 顶部
	float band_pos = y * bands + terrain * 1.5;
	float band_id = floor(band_pos);
	float band_f = fract(band_pos);

	float inside = step(y, top);
	// 侵蚀裂口
	float erode = fbm(vec2(cuv.x * 9.0 + sd * 4.0, top * 7.0));
	float gap = step(erode, 0.10 + occl * 0.30);
	inside *= 1.0 - gap;

	// 每层色：交替深浅，越高越暖
	float parity = mod(band_id, 2.0);
	vec3 band_col = mix(tint_core.rgb * 0.42, tint_core.rgb * 0.72, parity);
	band_col = mix(band_col, tint_hot.rgb * 0.8, clamp(band_id / bands - 0.45, 0.0, 0.5));
	band_col = mix(tint_deep.rgb * 1.4, band_col, inside);

	// 层边界亮线
	float edge = smoothstep(0.90, 1.0, band_f) * inside;

	// 顶层：一条亮线，像"地表"
	float surf = smoothstep(0.035, 0.0, abs(y - top)) * (1.0 - gap);

	// 节点：某些列顶部有一块亮砖
	float spark = 0.0;
	vec2 nd = floor(cuv * vec2(15.0, 7.0) + sd);
	if (hash21(nd) < nodes * 0.4) {
		spark = step(y, top) * smoothstep(top - 0.10, top - 0.02, y);
	}

	float ex = 1.0 - 0.18 * smoothstep(0.5, 1.0, abs(f.x - 0.5));
	float ey = 1.0 - 0.24 * smoothstep(0.5, 1.0, abs(f.y - 0.5));
	float bevel = ex * ey;

	vec3 col = band_col * bevel;
	col += tint_hot.rgb * edge * 0.28 * (0.6 + 0.4 * energy);
	col += tint_hot.rgb * surf * (0.55 + 0.5 * energy);
	col += tint_hot.rgb * spark * 0.55;
	col += tint_warn.rgb * gap * inside * 0.10;

	float seam = smoothstep(0.47, 0.5, max(abs(f.x - 0.5), abs(f.y - 0.5)));
	col *= 1.0 - seam * 0.45;
	col *= 1.0 - 0.42 * smoothstep(0.6, 1.5, length(p));
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}