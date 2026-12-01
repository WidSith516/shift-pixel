shader_type canvas_item;
render_mode blend_mix, unshaded;

// ═══════════════════════════════════════════════════════════════════════
// 候选 C · 走线（Circuit）—— 直角路径 + 脉冲，像神经/电路
//
// 概念：网格上按 hash 决定每格走线的方向，连成一条条直角路径，
//       脉冲沿路径流动。全部对齐到体素网格，所以"线"其实是"格"。
// 读法：亮的脉冲=此刻被说出口的事；断口=说不下去的地方。
//       遮挡越高，断口越多、脉冲越短。
// ═══════════════════════════════════════════════════════════════════════

uniform float frag : hint_range(0.0, 1.0) = 0.35;
uniform float occl : hint_range(0.0, 1.0) = 0.15;
uniform float energy : hint_range(0.0, 1.0) = 0.5;
uniform float nodes : hint_range(0.0, 1.0) = 0.4;
uniform float seed = 0.0;
uniform float voxel_px : hint_range(6.0, 40.0) = 15.0;
uniform vec4 tint_core : source_color = vec4(0.643, 0.776, 0.659, 1.0);
uniform vec4 tint_hot : source_color = vec4(0.851, 0.725, 0.514, 1.0);
uniform vec4 tint_warn : source_color = vec4(0.827, 0.608, 0.553, 1.0);
uniform vec4 tint_deep : source_color = vec4(0.043, 0.075, 0.094, 1.0);

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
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

	// 每格的"走线方向"：0=横 1=竖 2=交叉 3=弯 4=空
	float h = hash21(cell + sd * 31.0);
	float open_ratio = mix(0.42, 0.78, 1.0 - frag);          // 碎片化越高，通的路越少
	float open = step(h, open_ratio);
	float kind = hash21(cell + 7.0 + sd);

	// 格内线段：横线在中间 34% 高度，竖线在中间 34% 宽度
	float band = 0.17 + 0.06 * energy;
	float hline = 1.0 - smoothstep(band, band + 0.06, abs(f.y - 0.5));
	float vline = 1.0 - smoothstep(band, band + 0.06, abs(f.x - 0.5));

	float line = 0.0;
	if (kind < 0.38) line = hline;                            // 横
	else if (kind < 0.76) line = vline;                        // 竖
	else line = max(hline, vline);                             // 交叉/弯

	line *= open;

	// 脉冲：沿 x+y 走，速度由 energy 决定；断口由 occl 决定
	float phase = (cuv.x * 6.0 + cuv.y * 3.5) * (0.6 + 0.8 * energy) - TIME * (0.5 + energy);
	float pulse = pow(max(0.0, sin(phase * 6.2831)), 12.0);
	float frag_gate = step(hash21(cell * 1.7 + sd), 1.0 - occl * 0.55);   // 断口
	pulse *= frag_gate;

	// 节点：交叉点更亮
	float joint = 0.0;
	if (kind >= 0.76) joint = 0.6;
	float hotspot = step(hash21(cell * 3.1 + 5.0), nodes * 0.35);

	// 假挤出
	float ex = 1.0 - 0.20 * smoothstep(0.5, 1.0, abs(f.x - 0.5));
	float ey = 1.0 - 0.26 * smoothstep(0.5, 1.0, abs(f.y - 0.5));
	float bevel = ex * ey;

	// 底：极暗的网格点阵，给"板"的实体感
	float dotmask = (1.0 - smoothstep(0.0, 0.16, length(f - vec2(0.5)))) * 0.12;

	vec3 col = tint_deep.rgb;
	col += tint_core.rgb * line * (0.35 + 0.30 * energy) * bevel;
	col += tint_hot.rgb * line * pulse * (0.9 + 1.1 * energy) * bevel;
	col += tint_hot.rgb * joint * line * 0.25 * bevel;
	col += tint_hot.rgb * hotspot * line * 0.5;
	col += tint_core.rgb * dotmask * 0.35;
	col += tint_warn.rgb * (1.0 - frag_gate) * line * 0.35;

	float seam = smoothstep(0.47, 0.5, max(abs(f.x - 0.5), abs(f.y - 0.5)));
	col *= 1.0 - seam * 0.55;
	col *= 1.0 - 0.5 * smoothstep(0.5, 1.4, length(p));
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}