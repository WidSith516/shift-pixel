import base64
import pathlib
import re
import struct
import zlib

log = pathlib.Path(r"D:\shift-pixel\deliverables\d3c.out.log")
text = log.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
m = re.search(r"PAYLOAD diag3d ([A-Za-z0-9+/=]+)", text)
if not m:
    print("no payload")
    raise SystemExit(1)
raw = base64.b64decode(m.group(1))
out = pathlib.Path(r"D:\shift-pixel\deliverables\_diag_3d.png")
out.write_bytes(raw)
print("saved", len(raw))

# 分析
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
colors = {}
lum = []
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
    if y % 2 == 0:
        for x in range(0, stride, bpp * 2):
            r0, g0, b0 = line[x], line[x + 1], line[x + 2]
            colors[(r0 // 8, g0 // 8, b0 // 8)] = 1
            lum.append((0.2126 * r0 + 0.7152 * g0 + 0.0722 * b0) / 255)
print(f"PNG {w}x{h} colors={len(colors)} lum min={min(lum):.3f} max={max(lum):.3f} mean={sum(lum)/len(lum):.3f}")