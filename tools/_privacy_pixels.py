import sys
import numpy as np
from PIL import Image
for p in sys.argv[1:]:
    a=np.asarray(Image.open(p).convert("RGB")).astype(int)
    for name,c in {"cap_permission":(229,192,127),"cap_private":(226,161,155),"cap_threshold":(230,211,154)}.items():
        m=(np.abs(a[:,:,0]-c[0])<16)&(np.abs(a[:,:,1]-c[1])<16)&(np.abs(a[:,:,2]-c[2])<16)
        print(p.split("\\")[-1], name, int(m.sum()))
