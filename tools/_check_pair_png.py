from PIL import Image
from collections import Counter
p=r"D:\shift-pixel\deliverables\screenshots_v0.4\main\report_pair.png"
im=Image.open(p).convert("RGB"); W,H=im.size
print("size",W,H)
def lum(px): return 0.2126*px[0]+0.7152*px[1]+0.0722*px[2]
# 统计几种关键色（我们用过的：amber d9b983 / accent a4c6a8 / muted 7f9390 / text d6ddd2）
def near(c1,c2,t=26): return all(abs(a-b)<=t for a,b in zip(c1,c2))
targets={
 "amber_d9b983":(0xd9,0xb9,0x83),
 "accent_a4c6a8":(0xa4,0xc6,0xa8),
 "muted_7f9390":(0x7f,0x93,0x90),
 "text_d6ddd2":(0xd6,0xdd,0xd2),
 "rule_3b565d":(0x3b,0x56,0x5d),
}
counts={k:0 for k in targets}
for y in range(0,H,2):
    for x in range(0,W,2):
        px=im.getpixel((x,y))
        for k,t in targets.items():
            if near(px,t): counts[k]+=1
for k,v in counts.items(): print(f"{k:16s} {v}")
inked=sum(1 for y in range(0,H,3) for x in range(0,W,3) if lum(im.getpixel((x,y)))>100)
print("inked samples",inked)
print("has_two_colors", counts["amber_d9b983"]>5 and counts["accent_a4c6a8"]>5)
