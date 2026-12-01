import pathlib
p = pathlib.Path(r"D:\shift-pixel\prototype\runtime_acceptance_v3.gd")
s = p.read_text(encoding="utf-8")
lines = [l for l in s.splitlines() if 'DBG before select' not in l and 'DBG after select' not in l]
p.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("cleaned, lines:", len(lines))
