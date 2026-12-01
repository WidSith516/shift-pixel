extends Node
## 演示自动机（--demo-record）：按帧时间轴注入点击/按键，配合 Godot 的 --write-movie
## 由引擎直接录影，不依赖桌面截图或窗口焦点，保证画面干净、时序稳定。
##
## 坐标按 1280x720 视口（运行窗口与视口同尺寸，避免缩放换算）。
## 时间轴依据 Windows 实机 1600x900 截图坐标 × 0.8 得到。

const TOTAL_SECONDS := 93.0

const EVENTS := [
	{"t": 4.0, "type": "click", "x": 289, "y": 404},   # 开始新班次
	{"t": 7.5, "type": "click", "x": 294, "y": 270},   # 选择「人手不足」班次卡
	{"t": 10.0, "type": "click", "x": 874, "y": 604},  # 接过这一班
	{"t": 14.0, "type": "click", "x": 174, "y": 91},   # 名单里点开一位居民
	{"t": 18.0, "type": "click", "x": 1202, "y": 37},  # 进楼
	{"t": 22.0, "type": "key", "key": KEY_ESCAPE},      # 关闭新手引导
	{"t": 24.5, "type": "click", "x": 82, "y": 661},   # 开始本段
	{"t": 56.0, "type": "click", "x": 1156, "y": 661}, # 进入下一段
	{"t": 61.0, "type": "click", "x": 82, "y": 661},   # 开始本段（第 2 段）
	{"t": 87.0, "type": "click", "x": 1156, "y": 661}, # 进入下一段
]

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var elapsed := 0.0
	var index := 0
	while elapsed < TOTAL_SECONDS:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		while index < EVENTS.size() and elapsed >= float(EVENTS[index]["t"]):
			var event: Dictionary = EVENTS[index]
			if str(event["type"]) == "click":
				_click(Vector2(float(event["x"]), float(event["y"])))
			else:
				_key(int(event["key"]))
			index += 1
	print("DEMO_RECORD_DONE seconds=", elapsed, " events=", index)
	get_tree().quit(0)

func _click(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	Input.parse_input_event(motion)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = position
	down.global_position = position
	Input.parse_input_event(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = position
	up.global_position = position
	Input.parse_input_event(up)

func _key(keycode: int) -> void:
	var down := InputEventKey.new()
	down.keycode = keycode
	down.physical_keycode = keycode
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventKey.new()
	up.keycode = keycode
	up.physical_keycode = keycode
	up.pressed = false
	Input.parse_input_event(up)
