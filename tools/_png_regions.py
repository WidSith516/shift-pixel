import sys
from PIL import Image
import numpy as np
p=sys.argv[1]
im=Image.open(p).convert("RGB"); a=np.asarray(im).astype(int)
h,w,_=a.shape
print("size",w,h)
for name,(y0,y1,x0,x1) in {
 "top_bar":(0,60,0,w),
 "controls":(60,120,0,w),
 "viewport":(120,860,0,w),
 "bottom":(860,h,0,w),
}.items():
    r=a[y0:y1,x0:x1]; print(name,"mean",r.mean(axis=(0,1)).round(1),"std",r.std(axis=(0,1)).round(1),"bright%",round(float((r.mean(axis=2)>200).mean()*100),2))
# dark background share
print("dark%",round(float((a.mean(axis=2)<40).mean()*100),2))
# column profile coarse
for x0 in range(0,w,200):
    col=a[:,x0:x0+200]; print("x",x0,"mean",col.mean(axis=(0,1)).round(0),"std",round(float(col.std()),1))
