import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_pf.gd"
s.write_text('''extends SceneTree
const SK=preload("res://skill_system.gd")
const FACTORY=preload("res://resident_factory.gd")
func _initialize() -> void:
	var f=FACTORY.new(); f.setup(20261108)
	var r=f.make_roster(2,20261108)
	var sd=r[0].skills_detail
	print("PF sd_type=",typeof(sd)," size=",sd.size())
	var prof=SK.profile(sd)
	print("PF profile_size=",prof.size())
	if prof.size()>0:
		print("PF first=",prof[0])
	quit(0)
''',encoding="utf-8")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_pf.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_pf.txt").write_text(tt,encoding="utf-8")
print("done")
