extends RefCounted
## 启动链路：确认运行环境自带什么，以及缺东西时如何降级。
##
## 契约（与 tools/package_release.py 的 startup_contract 对应）：
##   1. exe 旁边有 EXHAUSTION LINE.pck 或当前发布名 SHIFT.pck
##   2. models/MODELS.json 可解析
##   3. 每个声明的模型文件存在且大小/哈希前缀匹配
##   4. 任一步失败 → 仍然能启动，降级为本地文本
##
## 这里只做"探测与判定"，不做推理。真正的模型客户端仍未接入，所以
## detect() 永远会把 inference 标成 unavailable —— 这是诚实的状态，不是占位。

const SCHEMA := 1


## 探测某个目录下的模型布局。返回状态字典，永远不抛错。
## {"pack": bool, "models_json": bool, "models": {name: "ok"|"missing"|"size"},
##  "inference": "available"|"unavailable", "degraded": bool, "reason": String}
static func detect(dir: String) -> Dictionary:
	var new_pack := dir.path_join("EXHAUSTION LINE.pck")
	var legacy_pack := dir.path_join("SHIFT.pck")
	var has_new := FileAccess.file_exists(new_pack)
	var has_legacy := FileAccess.file_exists(legacy_pack)
	var has_pack := has_new or has_legacy
	var out := {
		"dir": dir,
		"pack": has_pack,
		"legacy_pack": has_legacy,
		"models_json": false,
		"models": {},
		"inference": "unavailable",
		"degraded": true,
		"reason": "",
	}
	var mj := dir.path_join("models").path_join("MODELS.json")
	if not FileAccess.file_exists(mj):
		out["reason"] = "models/MODELS.json 缺失"
		return out
	var raw := FileAccess.get_file_as_string(mj)
	var doc = JSON.parse_string(raw)
	if not (doc is Dictionary):
		out["reason"] = "models/MODELS.json 解析失败"
		return out
	out["models_json"] = true
	var declared: Dictionary = (doc as Dictionary).get("models", {})
	var all_ok := true
	for name in declared:
		var info: Dictionary = declared[name]
		var path := dir.path_join("models").path_join(str(name))
		if not FileAccess.file_exists(path):
			(out["models"] as Dictionary)[str(name)] = "missing"
			all_ok = false
			continue
		var want := int(info.get("bytes", -1))
		var got := FileAccess.get_file_as_bytes(path).size()
		if want >= 0 and got != want:
			(out["models"] as Dictionary)[str(name)] = "size"
			all_ok = false
		else:
			(out["models"] as Dictionary)[str(name)] = "ok"
	out["degraded"] = not (all_ok and bool(out["pack"]))
	if not all_ok:
		out["reason"] = "模型文件与清单不符"
	elif not bool(out["pack"]):
		out["reason"] = "EXHAUSTION LINE.pck / SHIFT.pck 缺失"
	else:
		out["reason"] = "文件齐备，但推理客户端尚未接入"
	# 即便文件齐备，当前也没有推理实现 —— 保持 unavailable
	out["inference"] = "unavailable"
	return out


## 启动时的一句话说明（给日志/关于页用）
static func describe(st: Dictionary) -> String:
	var n := (st.get("models", {}) as Dictionary).size()
	var okn := 0
	for k in (st.get("models", {}) as Dictionary):
		if str((st["models"] as Dictionary)[k]) == "ok":
			okn += 1
	return "startup: pack=%s models=%d/%d inference=%s degraded=%s (%s)" % [
		str(st.get("pack", false)), okn, n, str(st.get("inference", "?")),
		str(st.get("degraded", true)), str(st.get("reason", ""))]
