import subprocess, json
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_ob.gd"
s.write_text('''extends SceneTree
const OBS=preload("res://observation_layer.gd")
const FACTORY=preload("res://resident_factory.gd")
func _initialize() -> void:
	var f=FACTORY.new()
	f.setup(20261108)
	var r=f.make_roster(4,20261108)
	for p in r:
		var o=f.observable_only(p)
		var t=JSON.stringify(o)
		for w in OBS.FORBIDDEN:
			if t.contains(str(w)):
				print("OB word=",w," in person ",p.id)
	quit(0)
''',encoding="utf-8")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_ob.gd"],capture_output=True,timeout=300)
t=r.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_ob.txt").write_text(t,encoding="utf-8")
print(t[:800])
