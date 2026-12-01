from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")
src = src.replace(" var n:=sim.state.residents.size()", " var n:int=sim.state.residents.size()")
src = src.replace(" var names:Array=[]\n", " var names:Array=[]\n")
p.write_text(src, encoding="utf-8")
print("fixed")
