import base64
import pathlib
import struct
import zlib

# 3D 渲染只有 34 色 —— 说明立方体几乎没有明暗渐变（顶点色没生效 or 光照没作用）。
# 判定：如果是"纯平色块"，同色区域内亮度方差≈0；如果有光照，一个面上会有渐变。
raw = pathlib.Path(r"D:\shift-pixel\deliverables\_diag_3d.png").read_bytes()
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

# 统计：非背景像素的色相分布 & 是否出现四维色
def px(x, y):
    off = x * bpp
    return rows[y][off], rows[y][off + 1], rows[y][off + 2]

bg = px(2, 2)
print("bg", bg)
hues = {}
lit = 0
tot = 0
for y in range(0, h, 2):
    for x in range(0, w, 2):
        r, g, b = px(x, y)
        tot += 1
        d = abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2])
        if d > 14:
            lit += 1
            mx, mn = max(r, g, b), min(r, g, b)
            if mx > 0 and (mx - mn) / mx > 0.12:
                hb = int(((0 if mx == r else (1 if mx == g else 2)) * 2 + (mn > mx * 0.6)) * 3) % 12
                hues[hb] = hues.get(hb, 0) + 1
print(f"lit={lit/tot*100:.2f}%  hue_bins={len(hues)}  {dict(list(hues.items())[:8])}")
