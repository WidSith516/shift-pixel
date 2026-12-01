import json,subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
r=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_src.gd"],capture_output=True,timeout=300)
txt=r.stdout.decode("utf-8",errors="replace")
out={}
for line in txt.splitlines():
    if line.startswith("SRC_JSON"):
        out=json.loads(line[9:])
Path(r"D:\shift-pixel\.tmp_sources.json").write_text(json.dumps(out,ensure_ascii=False,indent=1),encoding="utf-8")
print("wrote",len(out),"reports")
speakers={}
pairs={}
for e in out:
    speakers[e["speaker"]]=speakers.get(e["speaker"],0)+1
    pairs[e["pair"]]=pairs.get(e["pair"],0)+1
print("speakers:",speakers)
print("pairs:",pairs)
