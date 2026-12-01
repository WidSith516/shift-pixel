from pathlib import Path
for f in Path(r"D:\shift-pixel\prototype").glob("*.gd"):
    src=f.read_text(encoding="utf-8",errors="replace")
    n=src.count("func visible_profile(")
    if n>0:
        print(f.name,"count=",n)
