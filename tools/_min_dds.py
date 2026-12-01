from pathlib import Path
code = """extends SceneTree
const DDS=preload("res://disorder_defense_social.gd")
func _initialize() -> void:
	print("MIN start")
	var profiles=DDS.DISORDER_PROFILES.size()
	print("MIN profiles=",profiles)
	quit(0)
"""
Path(r"D:\shift-pixel\prototype\tests\_min.gd").write_text(code, encoding="utf-8")
print("written")
