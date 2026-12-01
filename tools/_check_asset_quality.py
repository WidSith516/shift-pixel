from PIL import Image
from pathlib import Path
d = Path(r"D:\shift-pixel\deliverables\assets_v1")
bg=(0x10,0x1a,0x20)
def near(c,t=18):
    return abs(c[0]-bg[0])<=t and abs(c[1]-bg[1])<=t and abs(c[2]-bg[2])<=t
out=[]
for p in sorted(d.glob("*.png")):
    im=Image.open(p).convert("RGB").resize((130,130))
    W,H=im.size
    nonbg=0
    for y in range(H):
        for x in range(W):
            px=im.getpixel((x,y))
            if not near(px) and sum(px)>90:
                nonbg+=1
    out.append(f"{p.stem:16s} {nonbg/(W*H)*100:5.1f}%")
Path(r"D:\shift-pixel\.tmp_aq.txt").write_text("\n".join(out),encoding="utf-8")
