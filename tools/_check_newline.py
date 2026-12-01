from pathlib import Path
src=Path(r"D:\shift-pixel\prototype\game_shell.gd").read_text(encoding="utf-8")
i=src.find('skill_block += "  %s %s %s')
line=src[i:i+230]
print("repr:", repr(line))
