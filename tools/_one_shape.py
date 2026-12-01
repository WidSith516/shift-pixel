from PIL import Image
p=r"D:\shift-pixel\deliverables\screenshots_v0.4\entry\avatar_04.png"
im=Image.open(p).convert("RGB"); W,H=im.size
def bg(px):
    r,g,b=px
    return (r+g+b)<120
print("W,H",W,H)
rows=[]
for y in range(H):
    xs=[x for x in range(W) if not bg(im.getpixel((x,y)))]
    if xs:
        cl=1
        for i in range(1,len(xs)):
            if xs[i]-xs[i-1]>4: cl+=1
        rows.append((y,len(xs),cl,min(xs),max(xs)))
if rows:
    y0,y1=rows[0][0],rows[-1][0]
    print(f"body y {y0}..{y1}  height {y1-y0}")
    for r in rows[::26]:
        rel=(r[0]-y0)/max(1,(y1-y0))
        print(f"y={r[0]:3d} t={rel:.2f} w={r[1]:3d} clusters={r[2]} x=[{r[3]},{r[4]}]  {'#'*(r[1]//8)}")
