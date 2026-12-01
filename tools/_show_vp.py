from pathlib import Path
t=Path(r"D:\shift-pixel\.tmp_vp.txt").read_text(encoding="utf-8",errors="replace")
i=t.find("VP snippet=")
seg=t[i:i+500]
Path(r"D:\shift-pixel\.tmp_snippet.txt").write_text(seg,encoding="utf-8")
print("written")
