import json
import pathlib
import struct
import zlib

d = pathlib.Path(r"D:\shift-pixel\deliverables\fractal_candidates")


def stats(path: pathlib.Path) -> tuple[int, float, float]:
    raw = path.read_bytes()
    w = h = ct = None
    pos, idat = 8, b""
    while pos < len(raw):
        ln = struct.unpack(">I", raw[pos:pos + 4])[0]
        typ = raw[pos + 4:pos + 8]
        chunk = raw[pos + 8:pos + 8 + ln]
        if typ == b"IHDR":
            w, h, _bd, ct = struct.unpack(">IIBB", chunk[:10])
        elif typ == b"IDAT":
            idat += chunk
        pos += 12 + ln
    data = zlib.decompress(idat)
    bpp = 4 if ct == 6 else 3
    stride = w * bpp
    prev = bytearray(stride)
    colors = set()
    lit = 0
    total = 0
    s = 0.0
    for y in range(h):
        fl = data[y * (stride + 1)]
        line = bytearray(data[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if fl == 1:
                line[x] = (line[x] + a) & 255
            elif fl == 2:
                line[x] = (line[x] + b) & 255
            elif fl == 3:
                line[x] = (line[x] + ((a + b) >> 1)) & 255
            elif fl == 4:
                pp = a + b - c
                pa, pb, pc = abs(pp - a), abs(pp - b), abs(pp - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        prev = line
        if y % 4 == 0:
            for x in range(0, stride, bpp * 4):
                r, g, bl = line[x], line[x + 1], line[x + 2]
                colors.add((r >> 3, g >> 3, bl >> 3))
                v = (0.2126 * r + 0.7152 * g + 0.0722 * bl) / 255.0
                s += v
                total += 1
                if v > 0.05:
                    lit += 1
    return len(colors), s / max(total, 1), lit / max(total, 1)


for p in sorted(d.glob("*.png")):
    c, m, lt = stats(p)
    flag = "" if (c > 40 and lt > 0.08) else "  <-- 可疑"
    print(f"{p.stem:26s} {p.stat().st_size:>7d}B colors={c:>4d} mean={m:.3f} lit={lt:.2f}{flag}")