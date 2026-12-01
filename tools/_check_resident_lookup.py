from pathlib import Path
src=Path(r"D:\shift-pixel\prototype\sim.gd").read_text(encoding="utf-8")
i=src.find("func resident(")
seg=src[i:i+300]
Path(r"D:\shift-pixel\.tmp_rl.txt").write_text(seg,encoding="utf-8")
print("written")
