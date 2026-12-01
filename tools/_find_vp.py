from pathlib import Path
src=Path(r"D:\shift-pixel\prototype\sim.gd").read_text(encoding="utf-8")
i=src.find("func visible_profile(")
seg=src[i:i+1200]
Path(r"D:\shift-pixel\.tmp_vpf.txt").write_text(seg,encoding="utf-8")
print("found at",i,"len",len(seg))
