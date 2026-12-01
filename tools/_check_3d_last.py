import base64
import pathlib
import re
import struct
import zlib

log = pathlib.Path(r"D:\shift-pixel\deliverables\d3h.out.log")
t = log.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
m = re.search(r"PAYLOAD diag3d ([A-Za-z0-9+/=]+)", t)
# 取最后一个（日志里 log 被重复打印时可能有多个）
allm = re.findall(r"PAYLOAD diag3d ([A-Za-z0-9+/=]+)", t)
b64 = allm[-1]
raw = base64.b64decode(b64)
out = pathlib.Path(r"D:\shift-pixel\deliverables\_diag_3d.png")
out.write_bytes(raw)
print("payload bytes:", len(raw), "occurrences:", len(allm))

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
            buckets[(r // 32, g // 32, b // 32)] = buckets.get((r // 32, g // 32, b // 32), 0) + 1
print(f"PNG {w}x{h} lit={lit/tot*100:.2f}% buckets={len(buckets)}")
for k, n in sorted(buckets.items(), key=lambda kv: -kv[1])[:10]:
    print(f"  rgb~({k[0]*32},{k[1]*32},{k[2]*32}) n={n}")