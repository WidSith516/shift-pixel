import json
import pathlib
import struct
import zlib

d = pathlib.Path(r"D:\shift-pixel\deliverables\voxel_graph")


def stats(path: pathlib.Path):
    raw = path.read_bytes()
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
    tot = 0
    s = 0.0
    hi = 0          # 过曝像素（接近纯白）
    vhi = 0         # 很亮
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
        if y % 3 == 0:
            for x in range(0, stride, bpp * 3):
                r, g, bl = line[x], line[x + 1], line[x + 2]
                v = (0.2126 * r + 0.7152 * g + 0.0722 * bl) / 255.0
                tot += 1
                s += v
                if v > 0.92:
                    hi += 1
                if v > 0.75:
                    vhi += 1
    return s / max(tot, 1), hi / max(tot, 1) * 100, vhi / max(tot, 1) * 100


for p in sorted(d.glob("*.png")):
    mean, over, vhi = stats(p)
    flag = "  <-- 过曝" if over > 0.5 else ""
    print(f"{p.stem:20s} mean={mean:.3f} 爆白={over:5.2f}% 很亮={vhi:5.2f}%{flag}")