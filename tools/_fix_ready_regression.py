import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_view.gd")
s = p.read_text(encoding="utf-8")

# 真正的 bug：插入 _process 时把 _ready 里的三行 _build_* 挤进了 _process。
# 结果 _ready 里什么也没建（camera/lights/env 都没创建），一切静默失效。
old = '''func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	if grow_amount < _grow_target:
		grow_amount = minf(_grow_target, grow_amount + delta * 0.85)
		_apply_growth()
	_build_camera()
	_build_lights()
	_build_environment()'''
new = '''func _ready() -> void:
	set_process(true)
	_build_camera()
	_build_lights()
	_build_environment()


func _process(delta: float) -> void:
	if grow_amount < _grow_target:
		grow_amount = minf(_grow_target, grow_amount + delta * 0.85)
		_apply_growth()'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("_ready restored: camera/lights/env now created")
