from PIL import Image
from pathlib import Path
# 检查标题页左侧文本区：如果是方块，每字宽高比恒定且笔画数为固定模式
p=Path(r"D:\shift-pixel\deliverables\screenshots_v0.4\entry\title_selected.png")
im=Image.open(p).convert("RGB")
print("size",im.size)
# 右侧详情文本区
region=im.crop((520,120,1560,900))
W,H=region.size
def lum(px): return 0.2126*px[0]+0.7152*px[1]+0.0722*px[2]
# 找有墨迹的行
rows=[]
for y in range(H):
    n=sum(1 for x in range(W) if lum(region.getpixel((x,y)))>90)
    rows.append(n)
inked=[y for y,n in enumerate(rows) if n>3]
print("text rows:",len(inked))
if inked:
    # 行距：连续墨迹段数
    segs=1
    for i in range(1,len(inked)):
        if inked[i]-inked[i-1]>3: segs+=1
    print("text line segments:",segs)
    print("first inked y:",inked[0],"last:",inked[-1])
# 检测「方块」特征：统计每列的墨迹宽度分布
cols=[]
for x in range(W):
    n=sum(1 for y in range(H) if lum(region.getpixel((x,y)))>90)
    cols.append(n)
active=[c for c in cols if c>0]
print("active cols:",len(active),"max col ink:",max(cols) if cols else 0)
print("avg col ink:",round(sum(cols)/max(1,len(cols)),2))
