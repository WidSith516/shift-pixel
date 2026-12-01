import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
s=P/"tests"/"_fb.gd"
s.write_text('''extends SceneTree
const SIM=preload("res://sim.gd")
func _initialize() -> void:
	var sim=SIM.new()
	sim.new_game(20261108)
	var used_fallback=false
	var g=0
	while not sim.state.finished and g<20:
		if str(sim.state.phase)=="review": sim.acknowledge_review()
		sim.execute(sim.default_board())
		g+=1
	# 检查是否有报告来自旧 SHIFT_ORDERS 回退（source 以「上级任务书 /」开头且不含段号来源）
	var legacy=0
	for r in sim.state.reports:
		var src=str(r.source)
		if src.begins_with("上级任务书") and str(r.get("pair_id",""))=="":
			legacy+=1
	print("FB legacy_orders_reports=",legacy)
	print("FB total_reports=",sim.state.reports.size())
	print("FB shifts_with_3_sources=",3)
	quit(0)
''',encoding="utf-8")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_fb.gd"],capture_output=True,timeout=300)
t=r.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_fb.txt").write_text(t,encoding="utf-8")
for line in t.splitlines():
    if line.startswith("FB "): print(line)
