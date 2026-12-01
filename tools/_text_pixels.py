from PIL import Image
from pathlib import Path
p=Path(r"D:\shift-pixel\.tmp_def6.png")
im=Image.open(p).convert("RGB")
W,H=im.size
def lum(px): return 0.2126*px[0]+0.7152*px[1]+0.0722*px[2]
# 文字是浅色（e4e7dc / 8fa5a3），背景是深色
bright=[(x,y) for y in range(0,H,2) for x in range(0,W,2) if lum(im.getpixel((x,y)))>90]
print("bright samples:",len(bright))
if bright:
    xs=[p[0] for p in bright]; ys=[p[1] for p in bright]
    print("bbox x",min(xs),max(xs),"y",min(ys),max(ys))
    # 分区域统计
    left=sum(1 for x,y in bright if x<92)
    main=sum(1 for x,y in bright if x>=92)
    print("left(nav)",left,"main(content)",main)
