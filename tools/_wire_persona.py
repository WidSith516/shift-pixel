from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\role_director.gd")
src = p.read_text(encoding="utf-8")

# 1) 加 persona 成员
old = '''var backend: String = "local"'''
new = '''var backend: String = "local"
## persona_adapter 实例：接模型时用；为空则走本地规则
var persona = null'''
if old in src:
    src = src.replace(old, new, 1)
    print("persona member added")
else:
    print("A NOT FOUND")

# 2) feedback_for 改为优先用 persona
old2 = '''func feedback_for(person: Dictionary, task_id: String, approach: String, hour: float) -> Dictionary:
	match backend:
		"model":
			# 模型后端未接：保持 local 结果，协议不变
			return local_feedback(person, task_id, approach, hour)
		_:
			return local_feedback(person, task_id, approach, hour)'''
new2 = '''func feedback_for(person: Dictionary, task_id: String, approach: String, hour: float) -> Dictionary:
	# 优先走 persona 适配器（模型或 mock）；失败或未配置则回退本地规则。
	# 协议一致：都返回 {decision, reason, utterance, confidence, source}
	if persona != null and backend != "local":
		var ctx := {"hour": hour, "approach": approach}
		var r: Dictionary = persona.request_feedback(person, task_id, ctx)
		if bool(r.get("ok", false)):
			return {
				"decision": str(r.get("decision", "accept")),
				"reason": str(r.get("reason", "")),
				"utterance": str(r.get("utterance", "")),
				"thought": str(r.get("thought", "")),
				"confidence": float(r.get("confidence", 0.5)),
				"source": str(r.get("source", "model")),
			}
		# 失败：回退，但记录原因
		var fb: Dictionary = local_feedback(person, task_id, approach, hour)
		fb["source"] = "local_fallback"
		fb["fallback_reason"] = str(r.get("reason", ""))
		return fb
	return local_feedback(person, task_id, approach, hour)'''
if old2 in src:
    src = src.replace(old2, new2, 1)
    print("feedback_for wired")
else:
    print("B NOT FOUND")

p.write_text(src, encoding="utf-8")
print("done")
