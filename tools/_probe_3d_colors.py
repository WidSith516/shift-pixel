import base64
import pathlib
import re
import struct
import zlib

log = pathlib.Path(r"D:\shift-pixel\deliverables\d3d.out.log")
text = log.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
m = re.search(r"PAYLOAD diag3d ([A-Za-z0-9+/=]+)", text)
raw = base64.b64decode(m.group(1))
out = pathlib.Path(r"D:\shift-pixel\deliverables\_diag_3d.png")
out.write_bytes(raw)

pos, idat, w, h, ct = 8, b"", 0, 0, 6
while pos < len(raw):
    ln = struct.unpack(">I", raw[pos:pos + 4])[0]
    typ = raw[pos + 4:pos + 8]
    ch = raw[pos + 8:pos + 8 + ln]
    if typ == b"IHDR":
        w, h, _bd, ct = struct.unpack(">IIBB", ch[:10])
    elif typ == b"IDAT":
        idat += ch
    pos += 12 + ln
data = zlib.decompress(idat)
bpp = 4 if ct == 6 else 3
stride = w * bpp
prev = bytearray(stride)
rows = []
for y in range(h):
    f = data[y * (stride + 1)]
    line = bytearray(data[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
    for x in range(stride):
        a = line[x - bpp] if x >= bpp else 0
        b = prev[x]
        c = prev[x - bpp] if x >= bpp else 0
        if f == 1:
            line[x] = (line[x] + a) & 255
        elif f == 2:
            line[x] = (line[x] + b) & 255
        elif f == 3:
            line[x] = (line[x] + ((a + b) >> 1)) & 255
        elif f == 4:
            pp = a + b - c
            pa, pb, pc = abs(pp - a), abs(pp - b), abs(pp - c)
            pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
            line[x] = (line[x] + pr) & 255
    prev = line
    rows.append(bytes(line))

bg = (rows[2][8], rows[2][9], rows[2][10])
print(f"PNG {w}x{h} bg={bg}")

# 找出所有明显的非背景色块，输出其 RGB 与位置
seen = {}
for y in range(0, h, 3):
    for x in range(0, w, 3):
        o = x * bpp
        r, g, b = rows[y][o], rows[y][o + 1], rows[y][o + 2]
        if abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2]) > 18:
            key = (r // 24, g // 24, b // 24)
            if key not in seen:
                seen[key] = (r, g, b, x, y, 1)
            else:
                rr, gg, bb, x0, y0, n = seen[key]
                seen[key] = (rr, gg, bb, x0, y0, n + 1)

top = sorted(seen.values(), key=lambda v: -v[5])[:10]
print("top colors (rgb, first x,y, count):")
for t in top:
    print(f"  rgb({t[0]:3d},{t[1]:3d},{t[2]:3d}) at ({t[3]},{t[4]}) n={t[5]}")

# 四维目标色
targets = {"memory": (0x88, 0x68, 0x43), "defense": (0x43, 0x76, 0x88),
           "impulse": (0x8f, 0x46, 0x6b), "relation": (0x44, 0x81, 0x3f)}
print("nearest match per dimension:")
for name, tg in targets.items():
    best = None
    bd = 999
    for t in top:
        d = abs(t[0] - tg[0]) + abs(t[1] - tg[1]) + abs(t[2] - tg[2])
        if d < bd:
            bd = d
            best = t
    print(f"  {name:9s} target {tg} -> {best[:3] if best else None} dist={bd}")