shader_type canvas_item;
render_mode blend_mix, unshaded;

// ═══════════════════════════════════════════════════════════════════════
// 候选 F · 镜厅（Mirror Hall）—— 分形房间：门中门，体素边缘发光
//
// 概念：把屏幕切成递归的"门框"，每一层向内缩并偏移一点，
//       形成无限套叠的房间。门框用体素方块拼出（每格一盏灯）。
// 读法：一层层套叠=一个人反复描述同一件事的不同版本；
//       门框的缺口=不愿再往里走。
//       这是最"空间"的一个，和灰盒场景语言最接近。
// ═══════════════════════════════════════════════════════════════════════

uniform float frag : hint_range(0.0, 1.0) = 0.35;
uniform float occl : hint_range(0.0, 1.0) = 0.15;
uniform float energy : hint_range(0.0, 1.0) = 0.5;
uniform float nodes : hint_range(0.0, 1.0) = 0.4;
uniform float seed = 0.0;
uniform float voxel_px : hint_range(6.0, 40.0) = 12.0;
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

	// 递归房间：每层缩 0.72、偏一点，最多 6 层
	float frame = 0.0;
	float depth = 0.0;
	float glow = 0.0;
	float hole = 0.0;
	vec2 q = p;
	float scale = 1.0;
	for (int i = 0; i < 6; i++) {
		// 每层的门框：|x| 与 |y| 的较大值落在 [a,b] 区间
		float m = max(abs(q.x), abs(q.y) * 1.05);
		float edge_lo = 0.86 - 0.035 * float(i);
		float edge_hi = 0.995;
		float on_frame = smoothstep(edge_lo - 0.02, edge_lo + 0.01, m)
			* (1.0 - smoothstep(edge_hi - 0.01, edge_hi + 0.02, m));
		if (on_frame > frame) {
			frame = on_frame;
			depth = float(i) / 6.0;
		}
		glow += on_frame * (1.0 - float(i) / 7.0) * 0.5;

		// 门洞：内圈更暗，像往深处看
		hole = 1.0 - smoothstep(0.0, 0.86, m);

		// 下一层：缩放 + 偏移
		q = q / (0.72 + 0.03 * sin(sd + float(i))) - vec2(0.10, -0.07) * (0.6 + 0.4 * frag);
		q = q * (0.96 + 0.04 * sin(TIME * 0.2 + float(i) * 1.3));
	}

	// 遮挡：门框缺口（门被挡住）
	float gate = 1.0;
	if (occl > 0.02) {
		float a = atan(p.y, p.x) + sd;
		float notch = step(abs(mod(a, 1.5708) - 0.7854), 0.05 + 0.28 * occl);
		gate = 1.0 - notch * 0.92;
	}
	frame *= gate;
	glow *= gate;

	// 体素灯：门框上每格一盏，密度受节点影响
	float lamp = 0.0;
	vec2 nd = cell + sd * 11.0;
	if (hash21(nd) < nodes * 0.55) {
		lamp = (1.0 - smoothstep(0.0, 0.42, length(f - vec2(0.5, 0.62))));
	}

	float ex = 1.0 - 0.18 * smoothstep(0.5, 1.0, abs(f.x - 0.5));
	float ey = 1.0 - 0.24 * smoothstep(0.5, 1.0, abs(f.y - 0.5));
	float bevel = ex * ey;

	vec3 col = tint_deep.rgb;
	// 深处的门洞：极暗的冷色，制造纵深
	col += tint_core.rgb * hole * 0.028 * (1.0 - depth);
	// 门框：越深越暗
	vec3 frame_col = mix(tint_core.rgb, tint_hot.rgb * 0.9, depth * 0.7);
	col += frame_col * (1.0 - depth * 0.62) * (0.32 + 0.30 * energy) * bevel;
	col += frame_col * glow * 0.09 * bevel;
	col += tint_hot.rgb * lamp * frame * (0.60 + 0.40 * energy);
	col += tint_warn.rgb * (1.0 - gate) * frame * 0.35;

	// 中心：一点热
	col += mix(tint_core.rgb, vec3(1.0), 0.4) * (1.0 - smoothstep(0.0, 0.10, length(p))) * 0.5;

	float seam = smoothstep(0.47, 0.5, max(abs(f.x - 0.5), abs(f.y - 0.5)));
	col *= 1.0 - seam * 0.5;
	col *= 1.0 - 0.66 * smoothstep(0.40, 1.30, length(p));
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}