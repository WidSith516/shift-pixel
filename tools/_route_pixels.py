import sys
import numpy as np
from PIL import Image
for p in sys.argv[1:]:
    a=np.asarray(Image.open(p).convert("RGB")).astype(int)
    # route color #7ec0c1 = 126,192,193 ; allow tolerance
    m=(np.abs(a[:,:,0]-126)<18)&(np.abs(a[:,:,1]-192)<18)&(np.abs(a[:,:,2]-193)<18)
    print(p.split("\\")[-1], "route-ish px:", int(m.sum()))
