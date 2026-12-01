from PIL import Image
import sys
p=r"D:\shift-pixel\deliverables\screenshots_v0.4\entry\creator_default.png"
im=Image.open(p).convert("RGB")
print("size",im.size)
# 预览区大致在中间 300..760 x, 80..960 y
crop=im.crop((300,80,780,960))
crop.save(r"D:\shift-pixel\.tmp_preview.png")
print("crop colors",len(crop.getcolors(maxcolors=1000000) or []))
# 统计非背景色像素
from collections import Counter
c=Counter(crop.getdata())
bg=c.most_common(1)[0][0]
print("bg",bg,"share",c.most_common(1)[0][1]/(crop.width*crop.height))
nonbg=sum(v for k,v in c.items() if k!=bg)
print("non-bg share",nonbg/(crop.width*crop.height))
print("top colors",c.most_common(6))
