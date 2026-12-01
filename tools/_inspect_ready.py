import pathlib

# camera.position 恒为 0：说明 _apply_camera 里 camera 是 null（早退），
# 或者 _build_camera 从未执行（_ready 被覆盖/未调用）。
p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s = p.read_text(encoding="utf-8")
i = s.find("func _ready")
print("---- _ready ----")
print(s[i:i + 320])
print("---- build end ----")
j = s.find("func build(")
k = s.find("func _color_for")
print(s[k - 300:k])
