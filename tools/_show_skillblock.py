from pathlib import Path
src=Path(r"D:\shift-pixel\prototype\game_shell.gd").read_text(encoding="utf-8")
i=src.find("var skill_block = ")
seg=src[i:i+1100]
Path(r"D:\shift-pixel\.tmp_sb.txt").write_text(seg,encoding="utf-8")
print("written")
