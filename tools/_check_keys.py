import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_ck.gd"
s.write_text('''extends SceneTree
const FACTORY=preload("res://resident_factory.gd")
func _initialize() -> void:
	var f=FACTORY.new(); f.setup(20261108)
	var r=f.make_roster(8,20261108)
	var p=r[0]
	print("CK has_skills_detail=",p.has("skills_detail"))
	print("CK has_goals=",p.has("goals"))
	print("CK skills_keys=",p.get("skills_detail",{}).keys())
	print("CK goals_size=",p.get("goals",[]).size())
	quit(0)
''',encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_ck.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_ck.txt").write_text(tt,encoding="utf-8")
print("done")
