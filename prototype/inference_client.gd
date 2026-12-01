extends RefCounted
## 推理客户端：可插拔传输 + 延后重试队列。
##
## 通道选择（本地 ONNX / 中转站 HTTP）尚未拍板，所以这里不预设其中一种：
##   · transport 是一个可替换的 Callable
##   · "local" 传输是确定性模板，今天就能跑通全链路，但它**不是模型**
##   · "http" 传输在缺少端点/密钥时诚实返回 unavailable，绝不假装成功
##   · 失败的请求进队列，按用户要求的"延后重试"在下一段再试，最多 N 次
##
## 状态字段 inference 会如实反映现在是哪种：local-template / remote / unavailable

const MAX_ATTEMPTS := 3

var transport := "local"
var endpoint := ""
var api_key := ""
var sidecar_path := ""
## 对话侧车（llama.cpp + GGUF）
var chat_sidecar := ""
var python_path := ""
var model_path := ""
var tokenizer_dir := ""
# 旧的随包产物（laya.onnx / laya.int8.onnx）是静态导出，只接受 53 个 token。
# tools/patch_onnx_dynamic.py 把 Concat 进 reshape 的 Constant [53] 改成 -1，
# 产出 laya.dyn.onnx / laya.dyn.int8.onnx，实测 24–320 token 全通（含 192 的真实前文）。
# 因此运行时**必须**指向 dyn 版本；静态版仅作对照保留。
const KNOWN_STATIC_SEQ := 53
const SUPPORTED_MODEL := "laya.dyn.int8.onnx"
var queue: Array = []          # [{ctx, event_text, attempts, last_error}]
var sent := 0
var failed := 0
var last_error := ""


func set_transport(kind: String, url: String = "", key: String = "") -> void:
	transport = kind
	endpoint = url
	api_key = key


func can_generate() -> bool:
	return not chat_sidecar.is_empty() and not python_path.is_empty()

func can_score() -> bool:
	return not sidecar_path.is_empty() and not python_path.is_empty() and not model_path.is_empty()

func status() -> String:
	match transport:
		"local":
			return "local-template"
		"local-chat":
			if chat_sidecar == "" or python_path == "":
				return "unavailable"
			return "local-chat"
		"local-onnx":
			if sidecar_path == "" or python_path == "" or model_path == "":
				return "unavailable"
			return "local-onnx"
		"http":
			if endpoint == "" or api_key == "":
				return "unavailable"
			return "remote"
		_:
			return "unavailable"


## 本地确定性回复：只用于跑通链路与离线降级，明确不是模型输出
func _local_reply(prompt: String, verb: String) -> String:
	var head := "（离线模板）"
	if prompt.find("否认") >= 0 and verb == "戳穿":
		return head + "他先是否认，随后改口说记错了，声音比刚才低。"
	if prompt.find("回避") >= 0:
		return head + "他把话题岔开，问你今天几点收工。"
	if verb == "施压":
		return head + "他没接话，手在膝盖上攥了一下。"
	return head + "他重复了一遍你的话，没有正面回答。"


## 发一次请求。返回值永远带 ok/reason/text/transport
func request(prompt: String, verb: String = "") -> Dictionary:
	var st := status()
	if st == "unavailable":
		failed += 1
		last_error = "传输不可用（%s）" % transport
		return {"ok": false, "reason": last_error, "text": "", "transport": transport}
	if st == "local-template":
		sent += 1
		return {"ok": true, "reason": "", "text": _local_reply(prompt, verb),
			"transport": "local", "is_model": false}
	# http 分支：此处不实现网络细节，如实报未接入
	failed += 1
	last_error = "远程传输未实现"
	return {"ok": false, "reason": last_error, "text": "", "transport": "http"}


## 配置本地 ONNX 侧车（python + 脚本 + 模型 + 分词器）
func configure_onnx(py: String, sidecar: String, model: String, tok_dir: String) -> void:
	python_path = py
	sidecar_path = sidecar
	model_path = model
	tokenizer_dir = tok_dir


## 把候选交给侧车打分。返回 {ok, index, reason, logits}
## 任何一步失败都如实返回 reason，绝不用模板冒充结果。
func score_candidates(options: Array, instructions: String, state: Dictionary,
		qtype: int = 0) -> Dictionary:
	var st := status()
	if st != "local-onnx":
		return {"ok": false, "reason": "本地 ONNX 未配置", "index": -1, "logits": []}
	if options.size() < 2:
		return {"ok": false, "reason": "候选不足 2 个", "index": -1, "logits": []}
	var payload := {
		"model_path": model_path, "tokenizer_dir": tokenizer_dir,
		"instructions": instructions, "options": options,
		"state": state, "qtype": qtype,
	}
	var encoded := Marshalls.raw_to_base64(JSON.stringify(payload).to_utf8_buffer())
	var out: Array = []
	var code := OS.execute(python_path,
		PackedStringArray([sidecar_path, encoded]), out, true)
	var text := ""
	if out.size() > 0:
		text = str(out[0])
	if text.strip_edges() == "":
		failed += 1
		last_error = "侧车无输出（exit %d）" % code
		return {"ok": false, "reason": last_error, "index": -1, "logits": []}
	var doc = JSON.parse_string(text)
	if not (doc is Dictionary):
		failed += 1
		last_error = "侧车输出无法解析"
		return {"ok": false, "reason": last_error, "index": -1, "logits": []}
	var d: Dictionary = doc
	if not bool(d.get("ok", false)):
		failed += 1
		last_error = str(d.get("reason", "未知错误"))
		return {"ok": false, "reason": last_error, "index": -1, "logits": []}
	sent += 1
	return {"ok": true, "index": int(d.get("index", -1)),
		"logits": d.get("logits", []), "act": d.get("act", []), "n_options": int(d.get("n_options", 0)), "n_tokens": int(d.get("n_tokens", 0)), "available_providers":d.get("available_providers",[]), "configured_providers":d.get("configured_providers",[]), "fallback_errors":d.get("fallback_errors",[]), "reason": "", "transport": "local-onnx",
		"is_model": true}

## 失败即入队（延后重试）
func request_or_defer(prompt: String, verb: String = "") -> Dictionary:
	var r := request(prompt, verb)
	if not bool(r["ok"]):
		queue.append({"prompt": prompt, "verb": verb, "attempts": 1,
			"last_error": str(r["reason"])})
	return r


## 下一段开头调用：把队列里的请求再试一遍
func retry_pending() -> Dictionary:
	var done: Array = []
	var still: Array = []
	for item in queue:
		var it: Dictionary = item
		var r := request(str(it["prompt"]), str(it["verb"]))
		if bool(r["ok"]):
			it["result"] = str(r["text"])
			done.append(it)
			continue
		it["attempts"] = int(it["attempts"]) + 1
		it["last_error"] = str(r["reason"])
		if int(it["attempts"]) < MAX_ATTEMPTS:
			still.append(it)
		else:
			it["result"] = ""
			it["exhausted"] = true
			done.append(it)
	queue = still
	return {"resolved": done, "pending": queue.size()}


func pending_count() -> int:
	return queue.size()


## 配置对话侧车（llama.cpp + GGUF）
func configure_chat(py: String, sidecar: String) -> void:
	python_path = py
	chat_sidecar = sidecar
	transport = "local-chat"


## 生成一句话。失败如实返回原因，绝不用模板冒充。
## 旧签名保留（探针与早期调用方在用），内部转成参数字典。
func generate(system: String, user: String, max_tokens: int = 64,
		temp: float = 0.8) -> Dictionary:
	return generate_params(system, user, {"max_tokens": max_tokens, "temp": temp})


## 带完整采样参数的一代。params 由 gen_params.gd 按"任务"合成，
## 侧车再叠上权重档案、按运行时能力裁掉不支持的开关，并把实际用的参数回传。
## 这样换权重不用改游戏代码：同一个 "talk" 任务，Qwen 拿 top_p 0.85，HakuChat 拿 0.9。
func generate_params(system: String, user: String, params: Dictionary = {}) -> Dictionary:
	if not can_generate():
		return {"ok": false, "reason": "对话侧车未配置", "text": ""}
	var payload := {"system": system, "user": user, "params": params}
	var encoded := Marshalls.raw_to_base64(JSON.stringify(payload).to_utf8_buffer())
	var out: Array = []
	var code := OS.execute(python_path,
		PackedStringArray([chat_sidecar, encoded]), out, true)
	var raw := ""
	if out.size() > 0:
		raw = str(out[0])
	if raw.strip_edges() == "":
		failed += 1
		last_error = "对话侧车无输出（exit %d）" % code
		return {"ok": false, "reason": last_error, "text": ""}
	# 侧车以 base64 信封返回（避免控制台代码页把中文打坏）
	var doc = JSON.parse_string(raw)
	if doc is Dictionary and (doc as Dictionary).has("b64"):
		var bytes := Marshalls.base64_to_raw(str((doc as Dictionary)["b64"]))
		doc = JSON.parse_string(bytes.get_string_from_utf8())
	if not (doc is Dictionary):
		failed += 1
		last_error = "对话侧车输出无法解析"
		return {"ok": false, "reason": last_error, "text": ""}
	var d: Dictionary = doc
	if not bool(d.get("ok", false)):
		failed += 1
		last_error = str(d.get("reason", "对话失败"))
		return {"ok": false, "reason": last_error, "text": ""}
	sent += 1
	return {"ok": true, "text": str(d.get("text", "")),
		"texts": d.get("texts", []),
		"params": d.get("params", {}), "dropped": d.get("dropped", []),
		"model":str(d.get("model", "")), "family":str(d.get("family", "")),
		"available_devices":d.get("available_devices", []), "gpu_attempted":bool(d.get("gpu_attempted",false)), "gpu_fallback":bool(d.get("gpu_fallback",false)),
		"ms": int(d.get("ms", 0)), "reason": ""}
