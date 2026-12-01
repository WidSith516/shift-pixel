from PIL import Image
from collections import Counter
p=r"D:\shift-pixel\deliverables\screenshots_v0.4\entry\creator_default.png"
im=Image.open(p).convert("RGB")
crop=im.crop((300,80,780,960))
c=Counter(crop.get_flattened_data() if hasattr(crop,'get_flattened_data') else crop.getdata())
# 背景色：暗色（建筑底/视口底）
def is_bg(px):
    r,g,b=px
    return (r+g+b)<150 or (abs(r-21)<12 and abs(g-34)<12 and abs(b-43)<12)
W,H=crop.size
rows=[]
for y in range(H):
    xs=[x for x in range(W) if not is_bg(crop.getpixel((x,y)))]
    if not xs:
        rows.append((y,0,0,0,0))
    else:
        # 找间隙数（腿应出现两个分离簇）
        clusters=1
        for i in range(1,len(xs)):
            if xs[i]-xs[i-1]>6: clusters+=1
        rows.append((y,len(xs),min(xs),max(xs),clusters))
# 打印采样行
print("y     count  xmin xmax clusters")
for y in range(0,H,28):
    r=rows[y]
    bar="#"*(r[1]//12)
    print(f"{y:4d} {r[1]:5d} {r[2]:4d} {r[3]:4d} {r[4]:2d}  {bar}")
# 找最宽行（躯干/肩）
widest=max(rows,key=lambda r:r[1])
print("\nwidest row:",widest)
# 找双腿分离的行
legrows=[r for r in rows if r[4]>=2]
print("rows with >=2 clusters:",len(legrows))
if legrows:
    print("leg region y:",legrows[0][0],"..",legrows[-1][0])
