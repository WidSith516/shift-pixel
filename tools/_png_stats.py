import sys
from PIL import Image
import numpy as np
for p in sys.argv[1:]:
    im=Image.open(p).convert("RGB"); a=np.asarray(im).astype(int)
    print(p.split("\\")[-1], im.size, "colors", len(np.unique(a.reshape(-1,3),axis=0)), "mean", a.mean(axis=(0,1)).round(1), "std", a.std(axis=(0,1)).round(1))
