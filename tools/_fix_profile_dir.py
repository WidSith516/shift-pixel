import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\body_shape.gd")
s = p.read_text(encoding="utf-8")

old = '''static func _lerp_profile(profile: Array, y: float) -> float:
	if y <= float(profile[0][0]):
		return float(profile[0][1])
	for i in range(profile.size() - 1):
		var a: float = float(profile[i][0])
		var b: float = float(profile[i + 1][0])
		if y <= a and y >= b:
			var t: float = (a - y) / maxf(a - b, 0.0001)
			return lerpf(float(profile[i][1]), float(profile[i + 1][1]), t)
	return float(profile[profile.size() - 1][1])'''
new = '''## 轮廓是"从高到低"排列的（y 递减）。所以：
##   高于第一个控制点 → 取第一个值；低于最后一个 → 取最后一个值。
## 之前写反了（用 y <= first），导致所有腿部截面都返回髋部半径，
## 于是整条腿是一个等粗的方柱——这正是"一根方条"的直接原因之一。
static func _lerp_profile(profile: Array, y: float) -> float:
	var n := profile.size()
	if y >= float(profile[0][0]):
		return float(profile[0][1])
	if y <= float(profile[n - 1][0]):
		return float(profile[n - 1][1])
	for i in range(n - 1):
		var a: float = float(profile[i][0])
		var b: float = float(profile[i + 1][0])
		if y <= a and y >= b:
			var t: float = (a - y) / maxf(a - b, 0.0001)
			return lerpf(float(profile[i][1]), float(profile[i + 1][1]), t)
	return float(profile[n - 1][1])'''
assert old in s
s = s.replace(old, new, 1)

# 躯干轮廓同理：低于髋部时取髋部值即可，但把边界写清楚
s = s.replace('''static func _lerp_torso(y: float) -> Array:
	var pts := TORSO_PROFILE
	if y <= float(pts[0][0]):
		return [float(pts[0][1]), float(pts[0][2])]''',
'''static func _lerp_torso(y: float) -> Array:
	var pts := TORSO_PROFILE
	if y <= float(pts[0][0]):
		return [float(pts[0][1]), float(pts[0][2])]
	if y >= float(pts[pts.size() - 1][0]):
		return [float(pts[pts.size() - 1][1]), float(pts[pts.size() - 1][2])]''')

p.write_text(s, encoding="utf-8")
print("profile interpolation direction fixed")