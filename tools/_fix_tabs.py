from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
lines = p.read_text(encoding="utf-8").splitlines()
out = []
for l in lines:
    if l.startswith("\t"):
        out.append(l.replace("\t", " "))
    else:
        out.append(l)
p.write_text("\n".join(out) + "\n", encoding="utf-8")
print("tabs converted")
