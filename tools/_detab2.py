from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")
lines = src.split("\n")
out = []
n = 0
for l in lines:
    if l.startswith("\t") or l.startswith(" \t") or l.startswith("\t "):
        out.append(l.replace("\t", " "))
        n += 1
    else:
        out.append(l)
p.write_text("\n".join(out), encoding="utf-8")
print("detabbed", n, "lines")
