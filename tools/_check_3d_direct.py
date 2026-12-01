import base64
import pathlib
import re
import struct
import zlib

# _probe_3d_colors.py 用的是旧文件（写死路径）——先确认它读的是刚写的那张。
p = pathlib.Path(r"D:\shift-pixel\deliverables\_diag_3d.png")
raw = p.read_bytes()
print("file bytes:", len(raw), "sha:", __import__("hashlib").sha256(raw).hexdigest()[:12])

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
# 统计非背景像素的色相分布
buckets = {}
lit = 0
tot = 0
for y in range(0, h, 2):
    for x in range(0, w, 2):
        o = x * bpp
        r, g, b = rows[y][o], rows[y][o + 1], rows[y][o + 2]
        tot += 1
        if abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2]) > 16:
            lit += 1
            key = (r // 32, g // 32, b // 32)
            buckets[key] = buckets.get(key, 0) + 1
print(f"lit={lit/tot*100:.2f}% distinct_color_buckets={len(buckets)}")
top = sorted(buckets.items(), key=lambda kv: -kv[1])[:10]
for k, n in top:
    print(f"  bucket rgb~({k[0]*32},{k[1]*32},{k[2]*32}) n={n}")