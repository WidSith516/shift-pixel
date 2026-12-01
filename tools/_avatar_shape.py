from PIL import Image
from pathlib import Path
def analyze(p):
    im=Image.open(p).convert("RGB"); W,H=im.size
    def bg(px):
        r,g,b=px
        return (r+g+b)<80
    rows=[]
    for y in range(H):
        xs=[x for x in range(W) if not bg(im.getpixel((x,y)))]
        if xs:
            clusters=1
            for i in range(1,len(xs)):
                if xs[i]-xs[i-1]>4: clusters+=1
            rows.append((y,len(xs),clusters,min(xs),max(xs)))
    if not rows: return None
    ys=[r[0] for r in rows]
    heights={}
    for r in rows: heights[r[0]]=r[1]
    # 检测腿部：下半部是否存在 2 簇
    mid=(min(ys)+max(ys))//2
    lower=[r for r in rows if r[0]>mid and r[2]>=2]
    upper=[r for r in rows if r[0]<=mid]
    return {"top":min(ys),"bottom":max(ys),"h":max(ys)-min(ys),
            "upper_maxw":max((r[1] for r in upper),default=0),
            "lower_maxw":max((r[1] for r in rows if r[0]>mid),default=0),
            "leg_split_rows":len(lower)}
for f in sorted(Path(r"D:\shift-pixel\deliverables\screenshots_v0.4\entry").glob("avatar_*.png")):
    r=analyze(f)
    print(f"{f.name}: {r}")
