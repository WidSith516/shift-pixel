from pathlib import Path
import json
from PIL import Image, ImageDraw

log = Path(r"D:\shift-pixel\deliverables\资源系统展示_v0.2\pcg_v5_manifest.log")
out_dir = Path(r"D:\shift-pixel\deliverables\资源系统展示_v0.2\screenshots")
out_dir.mkdir(parents=True, exist_ok=True)
raw = log.read_bytes()
if raw.startswith(b'\xff\xfe') or raw.startswith(b'\xfe\xff'):
    text = raw.decode('utf-16')
else:
    text = raw.decode('utf-8', errors='replace')
records = []
for line in text.splitlines():
    if not line.startswith("PCG_V5_MANIFEST "):
        continue
    records.append(json.loads(line[len("PCG_V5_MANIFEST "):]))

colors = {
    "public": (91, 142, 119),
    "permission": (177, 145, 87),
    "restricted": (167, 113, 103),
    "private": (91, 130, 143),
    "threshold": (166, 151, 101),
}

def draw_floor(d, rooms, floor, box):
    bx, by, bw, bh = box
    cells = []
    floor_rooms = [r for r in rooms if int(r.get("floor", 1)) == floor]
    for room in floor_rooms:
        for c in room.get("cells", []):
            cells.append((int(c[0]), int(c[1])))
    if not cells:
        d.text((bx, by), f"floor {floor}: no rooms", fill=(130, 150, 145))
        return
    min_x = min(c[0] for c in cells) - 3
    max_x = max(c[0] for c in cells) + 3
    min_y = min(c[1] for c in cells) - 3
    max_y = max(c[1] for c in cells) + 3
    scale = min((bw - 40) / max(1, max_x - min_x), (bh - 55) / max(1, max_y - min_y))
    d.rectangle((bx, by, bx + bw, by + bh), outline=(53, 81, 90), width=2)
    d.text((bx + 12, by + 10), f"Floor {floor} · {len(floor_rooms)} rooms", fill=(231, 194, 119))
    for room in floor_rooms:
        privacy = str(room.get("privacy", "public"))
        base = colors.get(privacy, (101, 120, 113))
        cells = room.get("cells", [])
        for c in cells:
            x = bx + 20 + (int(c[0]) - min_x) * scale
            y = by + 38 + (int(c[1]) - min_y) * scale
            d.rectangle((x, y, x + scale + 1, y + scale + 1), fill=base, outline=(24, 44, 49))
        if cells:
            cx = bx + 20 + (sum(int(c[0]) for c in cells) / len(cells) - min_x) * scale
            cy = by + 38 + (sum(int(c[1]) for c in cells) / len(cells) - min_y) * scale
            d.text((cx, cy), str(room.get("archetype", room.get("id", "")))[:13], fill=(242, 239, 218))

def draw_record(rec):
    m = rec["manifest"]
    rooms = m.get("rooms", [])
    img = Image.new("RGB", (1600, 1000), (8, 16, 21))
    d = ImageDraw.Draw(img)
    title = f"SHIFT / 第一律 v5 · Seed {rec['seed']}"
    d.text((28, 20), title, fill=(235, 201, 126))
    meta = f"generator={rec['generator']}  schema={rec['schema']}  diagnostics={len(rec['diagnostics'])}  rooms={len(rooms)}  manifest rasterization"
    d.text((28, 50), meta, fill=(177, 201, 194))
    draw_floor(d, rooms, 1, (28, 92, 740, 770))
    draw_floor(d, rooms, 2, (832, 92, 740, 770))
    d.text((28, 900), "颜色：public / permission / restricted / private / threshold；房间细胞直接取自 v5 manifest", fill=(151, 174, 169))
    d.text((28, 930), "第一律证据：Seed → 拓扑/有机几何/楼层房间变体。功能资源点与主流程功能变体尚未全部接入。", fill=(229, 151, 140))
    return img


for rec in records:
    img = draw_record(rec)
    img.save(out_dir / f"pcg_v5_seed_{rec['seed']}_manifest.png")
print(f"generated={len(records)}")
