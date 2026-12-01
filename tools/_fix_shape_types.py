import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\body_shape.gd")
s = p.read_text(encoding="utf-8")

# 腕高常量名写错：声明是 WRIST_Y，用成了 Y_WRIST_Y
s = s.replace("Y_WRIST_Y", "WRIST_Y")

# 显式类型，避免 Variant 推断报错
s = s.replace("			var ya := Y_ANKLE + (Y_HIP - Y_ANKLE)", "			var ya: float = Y_ANKLE + (Y_HIP - Y_ANKLE)")
s = s.replace("			var yb := Y_ANKLE + (Y_HIP - Y_ANKLE)", "			var yb: float = Y_ANKLE + (Y_HIP - Y_ANKLE)")
s = s.replace("			var ym := (ya + yb) * 0.5\n			var r := _lerp_profile(LEG_PROFILE, ym) * limb_m",
              "			var ym: float = (ya + yb) * 0.5\n			var r: float = _lerp_profile(LEG_PROFILE, ym) * limb_m")
s = s.replace("			var ya := WRIST_Y + (Y_SHOULDER - WRIST_Y)", "			var ya: float = WRIST_Y + (Y_SHOULDER - WRIST_Y)")
s = s.replace("			var yb := WRIST_Y + (Y_SHOULDER - WRIST_Y)", "			var yb: float = WRIST_Y + (Y_SHOULDER - WRIST_Y)")
s = s.replace("			var ym := (ya + yb) * 0.5\n			var r := _lerp_profile(ARM_PROFILE, ym) * limb_m",
              "			var ym: float = (ya + yb) * 0.5\n			var r: float = _lerp_profile(ARM_PROFILE, ym) * limb_m")

# 躯干切片里也有 Variant 推断
s = s.replace("		var ya := y0 + step * float(i)\n		var yb := ya + step\n		var ym := (ya + yb) * 0.5",
              "		var ya: float = y0 + step * float(i)\n		var yb: float = ya + step\n		var ym: float = (ya + yb) * 0.5")

# 骨节名表达式行也要显式类型
s = s.replace("			var bone := \"thigh_\" + (\"l\" if side < 0.0 else \"r\") if ym > Y_KNEE else (\"shin_\" + (\"l\" if side < 0.0 else \"r\"))",
              "			var bone: String = (\"thigh_\" if ym > Y_KNEE else \"shin_\") + (\"l\" if side < 0.0 else \"r\")")
s = s.replace("			var bone := \"upperarm_\" + (\"l\" if side < 0.0 else \"r\") if ym > ELBOW_Y else (\"forearm_\" + (\"l\" if side < 0.0 else \"r\"))",
              "			var bone: String = (\"upperarm_\" if ym > ELBOW_Y else \"forearm_\") + (\"l\" if side < 0.0 else \"r\")")
s = s.replace("		var foot_bone := \"foot_\" + (\"l\" if side < 0.0 else \"r\")",
              "		var foot_bone: String = \"foot_\" + (\"l\" if side < 0.0 else \"r\")")
s = s.replace("		var hand_bone := \"hand_\" + (\"l\" if side < 0.0 else \"r\")",
              "		var hand_bone: String = \"hand_\" + (\"l\" if side < 0.0 else \"r\")")
s = s.replace("		var col := cloth if ym > Y_WAIST - 0.02 else trouser",
              "		var col: Color = cloth if ym > Y_WAIST - 0.02 else trouser")

p.write_text(s, encoding="utf-8")
print("body_shape: types fixed")