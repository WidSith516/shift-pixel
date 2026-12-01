import subprocess
from pathlib import Path
G=Path(r"D:\saint_ruin\tools\godot\godot_console.exe"); P=Path(r"D:\shift-pixel\prototype")
rr=subprocess.run([str(G),"--headless","--path",str(P),"--script","res://tests/_vp.gd"],capture_output=True,timeout=300)
tt=rr.stdout.decode("utf-8",errors="replace")
Path(r"D:\shift-pixel\.tmp_vp.txt").write_text(tt,encoding="utf-8")
i=tt.find("VP snippet=")
Path(r"D:\shift-pixel\.tmp_snip2.txt").write_text(tt[i:i+700],encoding="utf-8")
print("ok")
