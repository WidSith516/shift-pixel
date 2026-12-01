import sys
import numpy as np
from PIL import Image
for p in sys.argv[1:]:
    im=Image.open(p).convert("RGB"); a=np.asarray(im).astype(int)
    v=a[120:860,:,:]
    print(p.split("\\")[-1], im.size, "colors", len(np.unique(v.reshape(-1,3),axis=0)),
          "bright%", round(float((v.mean(axis=2)>170).mean()*100),2),
          "dark%", round(float((v.mean(axis=2)<40).mean()*100),2))
