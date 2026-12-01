extends SceneTree
## startup_chain_probe — 启动链路契约（对应发布包 release_manifest.json）
##
## Godot 在本沙箱里无法写文件（FileAccess.open -> ERR 12），所以夹具由
## tools/make_chain_fixture.py 预先生成，本探针只读不写。
##
## 夹具：
##   testdata/chain/ok        pck + 清单 + 大小正确的模型
##   testdata/chain/missing   清单声明了模型但文件不存在
##   testdata/chain/size      模型存在但字节数与清单不符
##   testdata/chain/absent    整个目录不存在

const LINK = preload("res://model_link.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("SC PASS | ", label)
	else:
		failures.append(label)
		printerr("SC FAIL | ", label)

func _initialize() -> void:
	# ① 目录不存在
	var st0: Dictionary = LINK.detect("res://testdata/chain/absent")
	check(bool(st0["degraded"]), "absent_dir_degraded")
	check(not bool(st0["models_json"]), "absent_dir_no_manifest")
	check(str(st0["inference"]) == "unavailable", "absent_dir_no_inference")
	check(str(st0["reason"]).length() > 0, "absent_dir_has_reason")

	# ② 清单合法但模型缺失
	var st1: Dictionary = LINK.detect("res://testdata/chain/missing")
	check(bool(st1["models_json"]), "missing_manifest_parsed")
	check(str((st1["models"] as Dictionary).get("a.onnx", "")) == "missing",
		"missing_file_reported")
	check(bool(st1["degraded"]), "missing_file_degrades")

	# ③ 大小不符
	var st2: Dictionary = LINK.detect("res://testdata/chain/size")
	check(str((st2["models"] as Dictionary).get("a.onnx", "")) == "size",
		"size_mismatch_reported")
	check(bool(st2["degraded"]), "size_mismatch_degrades")

	# ④ 齐备
	var st3: Dictionary = LINK.detect("res://testdata/chain/ok")
	check(str((st3["models"] as Dictionary).get("a.onnx", "")) == "ok", "file_ok")
	check(bool(st3["pack"]), "pck_detected")
	check(not bool(st3["degraded"]), "all_present_not_degraded")
	# 关键诚实点：文件齐备也不代表能推理，客户端尚未接入
	check(str(st3["inference"]) == "unavailable", "inference_still_unavailable")

	# ⑤ 摘要
	var d: String = LINK.describe(st3)
	check(d.find("inference=unavailable") >= 0, "describe_reports_inference")
	check(d.find("degraded=false") >= 0, "describe_reports_degraded")
	check(d.find("models=1/1") >= 0, "describe_counts_models")

	print("SC SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("SC FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
