from PIL import Image
from pathlib import Path
# 检查家具区域是否有多种颜色（如果还是统一色块，家具区域颜色数会很低）
p=Path(r"D:\shift-pixel\deliverables\screenshots_v0.4\graybox_voxel\graybox_voxel_floor1.png")
im=Image.open(p).convert("RGB")
W,H=im.size
from collections import Counter
c=Counter(im.get_flattened_data() if hasattr(im,'get_flattened_data') else im.getdata())
print("total distinct colors:",len(c))
# 家具使用的调色板 key 对应颜色
targets={
 "trim_71817c":(0x71,0x81,0x7c),
 "buffer_596c68":(0x59,0x6c,0x68),
 "private_e2a19b":(0xe2,0xa1,0x9b),
 "floor_4b5b5a":(0x4b,0x5b,0x5a),
 "corridor_7d8e89":(0x7d,0x8e,0x89),
 "wall_a9b4a8":(0xa9,0xb4,0xa8),
}
def near(c1,c2,t=20): return all(abs(a-b)<=t for a,b in zip(c1,c2))
hits={}
for k,t in targets.items():
    hits[k]=sum(1 for px,n in c.items() if near(px,t))
for k,v in hits.items(): print(f"  {k:18s} {v}")
used=[k for k,v in hits.items() if v>200]
print("furniture palette keys in use:",used)
