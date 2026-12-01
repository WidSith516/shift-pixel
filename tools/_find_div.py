from pathlib import Path
import re
p=Path(r"D:\shift-pixel\prototype\voxel_asset_library.gd")
lines=p.read_text(encoding="utf-8").splitlines()
for i,l in enumerate(lines,1):
    # 找类似 "2.0 * w - 0.04), "wood", wear + 0.5))" 之前的裸 /
    # 或 float(i // 2) 这种在字典里的 //
    if "//" in l:
        print(i,"::",l)
