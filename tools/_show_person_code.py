from pathlib import Path
src=Path(r"D:\shift-pixel\prototype\game_shell.gd").read_text(encoding="utf-8")
i=src.find("func _select_person(")
j=src.find("func ", i+10)
seg=src[i:i+4200]
Path(r"D:\shift-pixel\.tmp_pc.txt").write_text(seg,encoding="utf-8")
print("written",len(seg))
