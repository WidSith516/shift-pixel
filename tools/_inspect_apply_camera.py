import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s = p.read_text(encoding="utf-8")

# 找到 orbit 与 _apply_camera，确认 yaw 真的进到 camera.position。
i = s.find("func _apply_camera")
print(s[i:i + 700])
print("----- orbit -----")
j = s.find("func orbit")
print(s[j:j + 260])
