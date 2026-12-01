from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\psyche_graph.gd")
src = p.read_text(encoding="utf-8")
old = '''	# 色相：从冷（0.52）到暖（0.09），经过中性（0.33）
	# 张力高往冷走，温暖高往暖走
	var h := 0.33
	h = lerpf(h, 0.52, tension * 0.6)
	h = lerpf(h, 0.09, warmth * 0.5)
	# 愤怒往锐（0.95 附近，跨 0）
	if anger > 0.4:
		var t := (anger - 0.4) / 0.6
		h = lerpf(h, 1.0 if h > 0.5 else 0.0, t * 0.4)'''
new = '''	# 色相：加权平均，不是链式 lerp（链式会互相抵消）
	# 冷 = 0.55（蓝绿），暖 = 0.08（橙），锐 = 0.95（红），深 = 0.75（紫）
	var weights := {
		"cold": tension * 1.2,
		"warm": warmth * 0.9,
		"sharp": anger * 1.0,
		"neutral": maxf(0.1, 1.0 - tension - warmth - anger),
	}
	var hues := {"cold": 0.55, "warm": 0.08, "sharp": 0.95, "neutral": 0.33}
	var wsum := 0.0
	var hsum := 0.0
	for k in weights:
		wsum += float(weights[k])
		hsum += float(weights[k]) * float(hues[k])
	var h: float = hsum / maxf(0.001, wsum)
	h = fmod(h, 1.0)'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("hue fixed")
else:
    print("NOT FOUND")
