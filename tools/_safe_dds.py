from pathlib import Path
code = '''extends SceneTree
const DDS=preload("res://disorder_defense_social.gd")
const FACTORY=preload("res://resident_factory.gd")
var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures.append(label)

func _make(cond: String, defs: Array) -> Dictionary:
	var active := {}
	for i in range(defs.size()):
		active[str(defs[i])] = {"intensity": 0.5, "remaining": 3, "started": 0,
			"target_type": "self", "protects": []}
	return {"id": "p_" + cond, "name": "T", "psyche": {"condition_id": cond},
		"defense_state": {"active": active, "accumulators": {}, "history": []}}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	print("SD start")
	check(DDS.DISORDER_PROFILES.size() == 8, "profiles_8")
	check(DDS.INTERACTIONS.size() == 8, "interactions_8")

	var boost_ok := 0
	for cid in DDS.DISORDER_PROFILES:
		var p: Dictionary = _make(str(cid), ["numbing"])
		if DDS.effective_defense_intensity(p, "numbing") > 0.5:
			boost_ok += 1
	check(boost_ok == 8, "all_boost")

	var p_no: Dictionary = _make("hypervigilance", ["scanning"])
	check(DDS.effective_defense_intensity(p_no, "numbing") == 0.0, "no_defense_zero")

	var coherent: Dictionary = _make("hypervigilance", ["scanning", "checking"])
	var coh: Dictionary = DDS.check_coherence(coherent)
	check(bool(coh.coherent), "coherent")
	check((coh.matched as Array).size() == 2, "both_matched")

	var incoherent: Dictionary = _make("hypervigilance", ["splitting"])
	check(not bool(DDS.check_coherence(incoherent).coherent), "incoherent")

	var a1: Dictionary = _make("social_withdrawal", ["avoidance"])
	var b1: Dictionary = _make("social_withdrawal", ["avoidance"])
	b1["id"] = "p2"
	var same: Dictionary = DDS.disorder_dynamics(a1, b1)
	check(str(same.kind) == "same", "same_disorder")

	var a2: Dictionary = _make("emotional_dysregulation", ["splitting"])
	var b2: Dictionary = _make("social_withdrawal", ["avoidance"])
	b2["id"] = "p3"
	var comp: Dictionary = DDS.disorder_dynamics(a2, b2)
	check(str(comp.kind) == "complementary", "complementary")

	var with_acc := 0
	for cid in DDS.DISORDER_PROFILES:
		var acc: Dictionary = DDS.disorder_accommodations(str(cid))
		if acc.is_empty():
			continue
		if (acc.environment as Array).is_empty() or (acc.communication as Array).is_empty() or (acc.avoid as Array).is_empty():
			continue
		with_acc += 1
	check(with_acc == 8, "accommodations_8")

	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(4, 20261108)
	var person: Dictionary = roster[0]
	person["defense_state"] = {"active": {"numbing": {"intensity": 0.6, "remaining": 3,
		"started": 0, "target_type": "self", "protects": []}}, "accumulators": {}, "history": []}
	var profile: Dictionary = DDS.full_profile(person)
	check(profile.has("disorder"), "profile_has_disorder")
	check(profile.has("accommodations"), "profile_has_acc")
	check((profile.defenses as Array).size() == 1, "profile_defenses")
	var d0: Dictionary = (profile.defenses as Array)[0]
	check(float(d0.effective_intensity) > float(d0.base_intensity), "profile_boost")

	var text := JSON.stringify(profile)
	var banned := ["抑郁","焦虑","障碍","诊断","症状","创伤后应激"]
	var found := 0
	for w in banned:
		if text.contains(w):
			found += 1
	check(found == 0, "no_diagnosis")

	print("SD SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("SD FAILURES | ", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
'''
Path(r"D:\shift-pixel\prototype\tests\disorder_social_probe.gd").write_text(code, encoding="utf-8")
print("rewritten safe")
