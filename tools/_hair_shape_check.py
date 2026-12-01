from PIL import Image
from pathlib import Path
# 头发应在头部区域上方/两侧增加体素。检测头顶以上的非背景像素宽度。
d=Path(r"D:\shift-pixel\deliverables\screenshots_v0.4\entry")
for f in sorted(d.glob("avatar_0*.png"))[:8]:
    im=Image.open(f).convert("RGB")
    W,H=im.size
    def bg(px): return sum(px)<80
    rows=[]
    for y in range(H):
        xs=[x for x in range(W) if not bg(im.getpixel((x,y)))]
        if xs: rows.append((y,len(xs),min(xs),max(xs)))
    if not rows: 
        print(f.name,"EMPTY"); continue
    top=rows[0][0]
    # 头部前 25% 的宽度变化反映发型体积
    head_rows=[r for r in rows if r[0] < top + (rows[-1][0]-top)*0.25]
    widths=[r[1] for r in head_rows]
    print(f"{f.name}: head_width min={min(widths)} max={max(widths)} spread={max(widths)-min(widths)}")
