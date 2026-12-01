import sys
import numpy as np
from PIL import Image
a=np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(int)
b=np.asarray(Image.open(sys.argv[2]).convert("RGB")).astype(int)
d=np.abs(a-b).sum(axis=2)
ys,xs=np.where(d>12)
print("changed px",len(xs))
if len(xs):
    print("bbox x",xs.min(),xs.max(),"y",ys.min(),ys.max())
    print("mean color A",a[ys,xs].mean(axis=0).round(1),"B",b[ys,xs].mean(axis=0).round(1))
