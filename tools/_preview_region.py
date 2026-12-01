from PIL import Image
from collections import Counter
p=r"D:\shift-pixel\deliverables\screenshots_v0.4\entry\creator_default.png"
im=Image.open(p).convert("RGB")
# 中间预览区（SubViewportContainer 在 HSplit 中部）
crop=im.crop((330,95,780,940))
crop.save(r"D:\shift-pixel\.tmp_preview.png")
W,H=crop.size
def bg(px):
    r,g,b=px
    return abs(r-21)<14 and abs(g-34)<14 and abs(b-43)<14
rows=[]
for y in range(H):
    xs=[x for x in range(W) if not bg(crop.getpixel((x,y)))]
    if xs:
        cl=1
        for i in range(1,len(xs)):
            if xs[i]-xs[i-1]>5: cl+=1
        rows.append((y,len(xs),cl,min(xs),max(xs)))
if rows:
    y0,y1=rows[0][0],rows[-1][0]
    print(f"preview body y {y0}..{y1} height {y1-y0}")
    for r in rows[::30]:
        rel=(r[0]-y0)/max(1,(y1-y0))
        print(f"t={rel:.2f} w={r[1]:3d} clusters={r[2]}  {'#'*(r[1]//8)}")
