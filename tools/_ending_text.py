import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_et.gd"
s.write_text('''extends SceneTree
const SIM=preload("res://sim.gd")
func _initialize() -> void:
	var sim=SIM.new()
	sim.new_game(20261108)
	var g=0
	while not sim.state.finished and g<20:
		if str(sim.state.phase)=="review": sim.acknowledge_review()
		sim.execute(sim.default_board())
		g+=1
	var e=sim.state.ending
	var sp=e.get("spokespeople",{})
	var out=""
	for block in [["career","职称与身份"],["community","互助与社区"],["testimony","记录与责任"]]:
		var meta=sp.get(block[0],{})
		out+="["+str(block[1])+"] ("+str(meta.get("label",""))+")\\n"
		out+=str(e[block[0]])+"\\n"
		out+="覆盖不到: "+str(meta.get("covers",""))+"\\n\\n"
	print("ET_TEXT_BEGIN")
	print(out)
	print("ET_TEXT_END")
	quit(0)
''',encoding="utf-8")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_et.gd"],capture_output=True,timeout=300)
t=r.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_et.txt").write_text(t,encoding="utf-8")
inside=False
for line in t.splitlines():
    if line.strip()=="ET_TEXT_BEGIN": inside=True; continue
    if line.strip()=="ET_TEXT_END": break
    if inside: print(line)
