import sys
import numpy as np
from PIL import Image
p=sys.argv[1]
a=np.asarray(Image.open(p).convert("RGB")).astype(int)
h,w,_=a.shape
# viewport region roughly 120..860
v=a[120:860,:,:]
cols,counts=np.unique(v.reshape(-1,3),axis=0,return_counts=True)
order=np.argsort(-counts)[:12]
print("top colors:",[(tuple(int(x) for x in cols[i]),int(counts[i])) for i in order])
# find rows that are largely one color (floor plates)
row_std=v.std(axis=(1,2))
flat=[int(y+120) for y,s in enumerate(row_std) if s<3]
print("flat rows count",len(flat), "first",flat[:10],"last",flat[-10:])
