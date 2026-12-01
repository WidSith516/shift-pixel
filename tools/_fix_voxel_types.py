import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\voxel_avatar.gd")
s = p.read_text(encoding="utf-8")

pairs = [
    ('\t\tvar bw := maxf(', '\t\tvar bw: float = maxf('),
    ('\t\tvar bh := float(last_stats.get(', '\t\tvar bh: float = float(last_stats.get('),
    ('\t\tvar b := last_stats.get(', '\t\tvar b: Array = last_stats.get('),
    ('\t\tvar base_y := 0.0', '\t\tvar base_y: float = 0.0'),
]
for old, new in pairs:
    if old in s:
        s = s.replace(old, new, 1)
        print("fixed:", old.strip()[:40])
    else:
        print("MISS:", old.strip()[:40])

p.write_text(s, encoding="utf-8")
print("saved")