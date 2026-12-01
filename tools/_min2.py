from pathlib import Path
code = """extends SceneTree
const DDS=preload("res://disorder_defense_social.gd")
const FACTORY=preload("res://resident_factory.gd")
func _initialize() -> void:
	print("M2 a")
	var f=FACTORY.new()
	f.setup(20261108)
	print("M2 b")
	var roster=f.make_roster(4,20261108)
	print("M2 roster=",roster.size())
	var person=roster[0]
	person["defense_state"]={"active":{"numbing":{"intensity":0.6,"remaining":3,"started":0,"target_type":"self","protects":[]}},"accumulators":{},"history":[]}
	print("M2 c")
	var profile=DDS.full_profile(person)
	print("M2 d keys=",profile.keys())
	quit(0)
"""
Path(r"D:\shift-pixel\prototype\tests\_min2.gd").write_text(code, encoding="utf-8")
print("written")
