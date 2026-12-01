from PIL import Image
p=r"D:\shift-pixel\deliverables\screenshots_v0.4\web_entry_title.png"
im=Image.open(p).convert("RGB"); W,H=im.size
from collections import Counter
c=Counter(im.get_flattened_data() if hasattr(im,'get_flattened_data') else im.getdata())
print("top colors:")
for col,n in c.most_common(8):
    print("  ",col,n,round(n/(W*H)*100,1),"%")
# 亮像素（文字）
def lum(px): return 0.2126*px[0]+0.7152*px[1]+0.0722*px[2]
bright=[(x,y) for y in range(H) for x in range(W) if lum(im.getpixel((x,y)))>100]
print("bright px:",len(bright))
if bright:
    xs=[p[0] for p in bright]; ys=[p[1] for p in bright]
    print("bbox x",min(xs),max(xs)," y",min(ys),max(ys))
    # 分块统计：左侧列表区 vs 右侧详情区
    left=sum(1 for x,y in bright if x<620)
    right=sum(1 for x,y in bright if x>=620)
    print("left(text hints)",left,"right(detail)",right)
