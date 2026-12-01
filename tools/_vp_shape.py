from PIL import Image
p=r"D:\shift-pixel\deliverables\screenshots_v0.4\entry\preview_viewport.png"
im=Image.open(p).convert("RGB"); W,H=im.size
print("viewport",W,H)
def bg(px):
    r,g,b=px
    return abs(r-21)<16 and abs(g-34)<16 and abs(b-43)<16
rows=[]
for y in range(H):
    xs=[x for x in range(W) if not bg(im.getpixel((x,y)))]
    if xs:
        cl=1
        for i in range(1,len(xs)):
            if xs[i]-xs[i-1]>5: cl+=1
        rows.append((y,len(xs),cl,min(xs),max(xs)))
if rows:
    y0,y1=rows[0][0],rows[-1][0]
    print(f"body y {y0}..{y1} height {y1-y0}")
    for r in rows[::max(1,(y1-y0)//22)]:
        rel=(r[0]-y0)/max(1,(y1-y0))
        print(f"t={rel:.2f} y={r[0]:3d} w={r[1]:3d} clusters={r[2]}  {'#'*(r[1]//6)}")
else:
    print("EMPTY viewport")
