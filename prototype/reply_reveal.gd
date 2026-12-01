extends RefCounted
## 回话上屏的节奏：等待 → 逐字 → 标点处停顿。
##
## 为什么需要它：生成一句要 2–4 秒，而这段黑箱今天是一整块空白，然后整句弹出，
## 读起来像系统弹窗而不是"他在说话"。把它拆成三段：
##   ① 等待：先落一行"…"，并让点数继续长（他在想）
##   ② 逐字：每字 BASE 秒
##   ③ 停顿：逗号 0.1s、句号 0.2s、问号 0.22s、省略号每点 0.09s
## 停顿不是装饰：中文的口语节奏就在标点上，等长逐字反而像机器打字。
##
## 这个类只算时间，不碰界面：探针可以用任意 dt 推它，实机由 _process 推。

## 每字基础间隔（秒）。0.022 × 12 字 ≈ 0.26s，短句不会拖沓
const BASE := 0.022

## 标点停顿表。键是单个字符；多字符的"……"靠单字"…"累加自然变长
const PAUSE := {
	"，": 0.10, "、": 0.08, "；": 0.12, "：": 0.12,
	"。": 0.20, "！": 0.20, "？": 0.22, "…": 0.09,
	"—": 0.10, "\n": 0.18, "」": 0.08, "”": 0.08,
}

var text := ""
var visible := 0
var done := false
var _acc := 0.0
var _delays: Array[float] = []


## speed > 1 更快（等待更短）。0.5 = 慢一倍，用于"他很难开口"这类场合
func begin(p_text: String, speed: float = 1.0) -> void:
	text = p_text
	visible = 0
	done = text == ""
	_acc = 0.0
	_delays.clear()
	var sp := maxf(0.2, speed)
	for i in text.length():
		_delays.append(char_delay(text.substr(i, 1)) / sp)


static func char_delay(ch: String) -> float:
	if PAUSE.has(ch):
		return BASE + float(PAUSE[ch])
	return BASE


## 推进 dt 秒。返回是否发生了变化（界面据此决定要不要重写文字）
func step(dt: float) -> bool:
	if done:
		return false
	if dt <= 0.0:
		return false
	_acc += dt
	var moved := false
	while visible < _delays.size() and _acc >= _delays[visible]:
		_acc -= _delays[visible]
		visible += 1
		moved = true
	if visible >= _delays.size():
		visible = _delays.size()
		done = true
		moved = true
	return moved


func shown() -> String:
	if text == "":
		return ""
	return text.substr(0, clampi(visible, 0, text.length()))


func is_done() -> bool:
	return done


## 整句上屏需要多久（不含等待）。界面用它给"跳过"按钮判时长
func total_time() -> float:
	var t := 0.0
	for d in _delays:
		t += d
	return t


## 等待行：点数按 0.35s 一档增长，最长三个点。空档用"…"而不是"..."，
## 与中文排印一致，也不会被当成省略号之外的标点。
static func waiting(elapsed: float) -> String:
	var n := int(maxf(0.0, elapsed) / 0.35) % 3
	return "…".repeat(n + 1)


## 生成失败时的过渡句：不要空白，也不要假装是他说的话
static func waiting_note(elapsed: float) -> String:
	if elapsed < 1.2:
		return "他在斟酌" + waiting(elapsed)
	if elapsed < 2.6:
		return "他还没开口" + waiting(elapsed)
	return "他沉默了很久" + waiting(elapsed)
