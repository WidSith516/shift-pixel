import sys
import numpy as np
from PIL import Image
def load(p): return np.asarray(Image.open(p).convert("RGB")).astype(int)
a=load(sys.argv[1]); b=load(sys.argv[2])
d=np.abs(a-b)
print("mean_abs_diff", round(float(d.mean()),2), "pixels_changed%", round(float((d.sum(axis=2)>12).mean()*100),2))
