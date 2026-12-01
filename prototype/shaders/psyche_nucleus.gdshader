shader_type canvas_item;
render_mode blend_mix, unshaded;

// ═══════════════════════════════════════════════════════════════════════════
// 精神核 · 从核生成的分形（nucleus-driven fractal）
//
// 设计原则（针对"可读性太低 / 橘色不可辨"的反馈重做）：
//   1. 只有 4 个激活区，每区 2–3 根粗枝 —— 数量少才能读
//   2. 枝有 3 级明度带（深/中/热），不是连续渐变 —— 分段才看得出层级
//   3. 生长是从核向外推的：growth 控制长度，能看见"长出来"
//   4. 流光沿枝向外跑：一段高亮 + 拖尾，速度随 arousal
//   5. 核有实体圆盘 + 热环，作为一切的原点
//   6. 橘色用三段明确色阶（#ff9a4a / #e0611c / #6e2a0c），不再用发灰的沙色
//
// 四种核（nucleus_kind）生成不同的形态：
//   0 记忆核：枝在中途分叉（回忆不走直线）
//   1 防御核：枝提前停住，外围出现护环（挡在外面）
//   2 冲动核：枝越过边界、末端鼓大（刹不住）
//   3 关系核：枝穿过核连到对侧（条条线都连着别人）
// ═══════════════════════════════════════════════════════════════════════════

uniform int nucleus_kind : hint_range(0, 3) = 0;
uniform float growth : hint_range(0.0, 1.0) = 1.0;      // 生长进度
uniform float arousal : hint_range(0.0, 1.0) = 0.5;     // 唤起：流光速度与亮度
uniform float valence : hint_range(-1.0, 1.0) = 0.0;    // 情感：负→橘红，正→青绿
uniform vec4 region : source_color = vec4(1.0, 0.7, 0.5, 0.3); // 四区激活
uniform float seed = 0.0;
uniform float flow_speed : hint_range(0.0, 3.0) = 1.0;
uniform float stroke_px = 1.6;                          // 抗锯齿基准

// 橘色三段（提高饱和度与明度差，保证可辨）
uniform vec3 col_hot  = vec3(1.000, 0.604, 0.290);      // #ff9a4a
uniform vec3 col_mid  = vec3(0.878, 0.380, 0.110);      // #e0611c
uniform vec3 col_deep = vec3(0.431, 0.165, 0.047);      // #6e2a0c
uniform vec3 col_cool = vec3(0.643, 0.776, 0.659);      // #a4c6a8 正向时混入
uniform vec3 col_base = vec3(0.016, 0.031, 0.043);      // #04080b

const float TAU_CONST = 6.28318530718;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

// 到一条从核出发的射线的距离（沿距离、垂距）
void ray(vec2 p, float ang, out float along, out float perp) {
	vec2 d = vec2(cos(ang), sin(ang));
	along = dot(p, d);
	perp = abs(dot(p, vec2(-d.y, d.x)));
}

// 一根枝：返回 3 级明度带上"最亮的那一级"
float stroke(float along, float perp, float len, float w0, float taper) {
	if (along < 0.0 || along > len) return 0.0;
	float w = w0 * (1.0 - taper * clamp(along / max(len, 0.001), 0.0, 1.0));
	float aa = stroke_px * 0.0016;
	return 1.0 - smoothstep(w - aa, w + aa, perp);
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / max(res.y, 1.0);
	vec2 p = vec2((UV.x - 0.5) * aspect, UV.y - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float sd = seed * TAU_CONST;
	float t = TIME * flow_speed;
	// 线宽随分辨率缩放：小窗口下同样粗细才读得出来
	float px = res.y / 600.0;

	// ── 情感 → 颜色（负向偏橘红，正向偏青绿）─────────────────────────
	float pos = clamp(valence * 0.5 + 0.5, 0.0, 1.0);
	vec3 hot = mix(col_hot, mix(col_hot, col_cool, 0.55), pos);
	vec3 mid = mix(col_mid, mix(col_mid, col_cool * 0.85, 0.45), pos);

	// ── 四区：每区一个激活值，决定该区的长度与亮度 ──────────────────
	float sector_f = (a + 3.14159265) / TAU_CONST * 4.0;     // 0..4
	float sector = floor(sector_f);
	float act = 0.0;
	if (sector < 1.0) act = region.r;
	else if (sector < 2.0) act = region.g;
	else if (sector < 3.0) act = region.b;
	else act = region.a;
	act = clamp(act, 0.0, 1.0);

	// ── 核：实体圆盘 + 热环 ────────────────────────────────────────
	float core_r = 0.085 + 0.03 * arousal;
	float core = 1.0 - smoothstep(core_r - 0.008, core_r + 0.004, r);
	float core_ring = smoothstep(core_r - 0.030, core_r - 0.012, r) * (1.0 - smoothstep(core_r - 0.010, core_r + 0.002, r));
	// 轴针：四条细线，让"方向"可读
	float pin = 0.0;
	for (int k = 0; k < 4; k++) {
		float pa = float(k) * TAU_CONST / 4.0 + TAU_CONST / 8.0 + sd * 0.15;
		float al, pe;
		ray(p, pa, al, pe);
		pin = max(pin, stroke(al, pe, 0.30, 0.0035 * px, 0.4) * 0.55);
	}

	// ── 枝 ──────────────────────────────────────────────────────────
	float ink = 0.0;        // 0..1 亮度（3 级带上取最大）
	float flow = 0.0;       // 流光
	float aux = 0.0;        // 辅助结构（护环 / 分叉 / 弦）

	for (int s = 0; s < 4; s++) {
		float base = float(s) * TAU_CONST / 4.0 + TAU_CONST / 8.0 + sd * 0.7;
		float sact = 0.0;
		if (s == 0) sact = region.r;
		else if (s == 1) sact = region.g;
		else if (s == 2) sact = region.b;
		else sact = region.a;
		sact = clamp(sact, 0.05, 1.0);

		// 该区的生长：不同区有先后，避免同时长出来
		float g = clamp(growth * 1.55 - float(s) * 0.14, 0.0, 1.0);
		float grow_len = mix(0.18, 1.02, g) * mix(0.45, 1.0, sact);

		int branches = 2;
		if (nucleus_kind == 1) branches = 3;

		for (int j = 0; j < 2; j++) {
			float off = (float(j) - 0.5) * 0.30 * (1.0 - 0.35 * sact);
			float ang = base + off;
			float al, pe;
			ray(p, ang, al, pe);
			float w0 = (0.027 + 0.015 * sact) * px;

			// 主枝
			float st = stroke(al, pe, grow_len, w0, 0.55);

			// 分级：沿枝切 3 段，越外越亮
			float seg = clamp(al / max(grow_len, 0.001), 0.0, 1.0);
			float level = 0.78;
			if (seg >= 0.42) level = 1.18;
			if (seg >= 0.76) level = 1.58;
			ink = max(ink, st * level * mix(0.45, 1.0, sact));

			// 流光：一段高亮向枝外跑
			float ph = fract(seg - t * (0.35 + 0.55 * arousal) + float(s) * 0.21 + float(j) * 0.13);
			float pulse = smoothstep(0.0, 0.10, ph) * (1.0 - smoothstep(0.10, 0.26, ph));
			flow = max(flow, st * pulse * (0.35 + 1.35 * arousal));

			// 形态差异
			if (nucleus_kind == 0) {
				// 记忆：60% 处一分二
				float fork_at = 0.58;
				if (al > grow_len * fork_at) {
					float sub = al - grow_len * fork_at;
					float lim = grow_len * (1.0 - fork_at);
					float a1 = ang + 0.26;
					float a2 = ang - 0.26;
					float t1 = stroke(sub, abs(dot(p, vec2(-sin(a1), cos(a1)))), lim, w0 * 0.62, 0.5);
					float t2 = stroke(sub, abs(dot(p, vec2(-sin(a2), cos(a2)))), lim, w0 * 0.62, 0.5);
					aux = max(aux, max(t1, t2) * 0.8 * mix(0.5, 1.0, sact));
				}
			} else if (nucleus_kind == 1) {
				// 防御：外围护环（按区留缺口）
				float rr = 0.62 + 0.03 * sin(float(s) * 1.7 + sd);
				float ring = (1.0 - smoothstep(0.004, 0.012, abs(r - rr)));
				float gap = smoothstep(0.16, 0.30, abs(mod(a - base + 3.14159, TAU_CONST) - 3.14159));
				aux = max(aux, ring * gap * 0.85 * mix(0.4, 1.0, sact));
			} else if (nucleus_kind == 2) {
				// 冲动：越过边界 + 末端鼓大
				float over = stroke(al, pe, grow_len * 1.22, w0, 0.15);
				float bulge = 0.0;
				if (al > grow_len * 0.86) {
					float d = length(p - vec2(cos(ang), sin(ang)) * grow_len * 0.95);
					bulge = (1.0 - smoothstep(0.012, 0.040, d)) * 0.9;
				}
				aux = max(aux, max(over * 0.9, bulge) * mix(0.4, 1.0, sact));
			} else {
				// 关系：穿过核连到对侧（弦）
				float chord_ang = base + TAU_CONST * 0.5 + 0.06 * sin(sd + float(s));
				float ca, cp;
				ray(p, chord_ang, ca, cp);
				float chord = stroke(ca, cp, 0.86, w0 * 0.55, 0.25);
				aux = max(aux, chord * 0.72 * mix(0.4, 1.0, sact));
			}
		}
	}

	// ── 主干：每区一根粗干线，让"四个激活区"一眼可数 ───────────────
	float trunk = 0.0;
	for (int s2 = 0; s2 < 4; s2++) {
		float tb = float(s2) * TAU_CONST / 4.0 + TAU_CONST / 8.0 + sd * 0.7;
		float sact2 = 0.0;
		if (s2 == 0) sact2 = region.r;
		else if (s2 == 1) sact2 = region.g;
		else if (s2 == 2) sact2 = region.b;
		else sact2 = region.a;
		sact2 = clamp(sact2, 0.10, 1.0);
		float g2 = clamp(growth * 1.45 - float(s2) * 0.10, 0.0, 1.0);
		float tl, tp;
		ray(p, tb, tl, tp);
		float tw = (0.044 + 0.020 * sact2) * px;
		float tk = stroke(tl, tp, mix(0.20, 0.94, g2) * mix(0.55, 1.0, sact2), tw, 0.42);
		trunk = max(trunk, tk * mix(0.45, 1.0, sact2) * (0.75 + 0.55 * arousal));
	}

	// ── 合成：底 + 核 + 枝 + 流光 ─────────────────────────────────
	vec3 col = col_base;

	// 底盘：一圈很淡的径向底，让枝的轮廓有着落（否则纯黑上细线读不出结构）
	col += mid * 0.075 * (1.0 - smoothstep(0.10, 0.92, r));
	col += col_deep * 0.16 * smoothstep(1.05, 0.55, r);

	// 刻度：每 30° 一根短刻线，提供可数的参考系
	for (int k2 = 0; k2 < 12; k2++) {
		float ta = float(k2) * TAU_CONST / 12.0 + sd * 0.1;
		float tal, tpe;
		ray(p, ta, tal, tpe);
		float tick = stroke(tal, tpe, 0.075, 0.0022 * px, 0.2) * step(0.78, r) * step(r, 0.92);
		col += mid * tick * 0.55;
	}

	// 核：热盘 + 外环
	col = mix(col, mid * 1.35, core * 0.92);
	col = mix(col, hot, core * 0.72);
	col += hot * core_ring * (0.55 + 0.95 * arousal);
	col += hot * (1.0 - smoothstep(0.0, 0.20, r)) * (0.35 + 0.75 * arousal);

	// 轴针
	col += mid * pin * 0.55;

	// 主干（粗，先铺底）
	col = mix(col, mid * 1.15 + hot * 0.12, trunk * 0.95);
	col += hot * pow(trunk, 1.6) * 0.55;

	// 枝（3 级带）
	vec3 branch_col = mid * 1.05 + hot * 0.22;
	col = mix(col, branch_col, clamp(ink, 0.0, 1.0) * 1.0);
	col += hot * pow(clamp(ink - 0.85, 0.0, 1.5), 1.35) * 1.5;

	// 辅助结构（更暗，但不能没有）
	col = mix(col, mix(col_deep, mid, 0.8), clamp(aux, 0.0, 1.0) * 0.95);

	// 流光：加色，明显到能看见在跑
	col += hot * flow * 1.75;
	col += hot * pow(flow, 5.0) * 1.3;

	// 暗角
	col *= 1.0 - 0.45 * smoothstep(0.62, 1.40, r);

	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}