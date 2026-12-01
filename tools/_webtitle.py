from PIL import Image
p=r"D:\shift-pixel\deliverables\screenshots_v0.4\web_entry_title.png"
im=Image.open(p).convert("RGB"); W,H=im.size
def lum(px): return 0.2126*px[0]+0.7152*px[1]+0.0722*px[2]
inked=[(x,y) for y in range(0,H,2) for x in range(0,W,2) if lum(im.getpixel((x,y)))>110]
print("size",W,H,"inked samples",len(inked))
if inked:
    xs=[p[0] for p in inked]; ys=[p[1] for p in inked]
    print("x range",min(xs),max(xs),"y range",min(ys),max(ys))
