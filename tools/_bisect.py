from pathlib import Path
# 逐段测试，找到第一段挂起的地方
tests = [
    ("A", 'var p=_make("hypervigilance",["numbing"])\n\tprint("OK ", DDS.effective_defense_intensity(p,"numbing"))'),
    ("B", 'var p=_make("hypervigilance",["scanning"])\n\tprint("OK ", DDS.check_coherence(p))'),
    ("C", 'var a=_make("social_withdrawal",["avoidance"])\n\tvar b=_make("social_withdrawal",["avoidance"])\n\tb["id"]="p2"\n\tprint("OK ", DDS.disorder_dynamics(a,b))'),
    ("D", 'print("OK ", DDS.disorder_accommodations("hypervigilance").keys())'),
]
for tag, body in tests:
    code = '''extends SceneTree
const DDS=preload("res://disorder_defense_social.gd")
func _make(cond: String, defs: Array) -> Dictionary:
	var active := {}
	for i in range(defs.size()):
		active[str(defs[i])] = {"intensity": 0.5, "remaining": 3, "started": 0,
			"target_type": "self", "protects": []}
	return {"id": "p_" + cond, "name": "T", "psyche": {"condition_id": cond},
		"defense_state": {"active": active, "accumulators": {}, "history": []}}
func _initialize() -> void:
	print("BS start ''' + tag + '''")
	''' + body + '''
	quit(0)
'''
    Path(rf"D:\shift-pixel\prototype\tests\_bs_{tag}.gd").write_text(code, encoding="utf-8")
print("written 4 tests")
