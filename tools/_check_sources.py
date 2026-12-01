import json,subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_src.gd"
s.write_text('''extends SceneTree
const SIM=preload("res://sim.gd")
func _initialize() -> void:
	var sim=SIM.new()
	sim.new_game(20261108)
	if str(sim.state.phase)=="review": sim.acknowledge_review()
	sim.execute(sim.default_board())
	var out=[]
	for r in sim.state.reports:
		out.append({"source":str(r.source),"speaker":str(r.get("speaker_kind","")),"pair":str(r.get("pair_id","")),"text":str(r.text).substr(0,40)})
	print("SRC_JSON ",JSON.stringify(out))
	quit(0)
''',encoding="utf-8")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_src.gd"],capture_output=True,timeout=300)
txt=r.stdout.decode("utf-8",errors="replace")
for line in txt.splitlines():
    if line.startswith("SRC_JSON"):
        for e in json.loads(line[9:]):
            print(f'{e["speaker"]:12s} pair={e["pair"]:12s} {e["source"][:24]:26s} {e["text"]}')
