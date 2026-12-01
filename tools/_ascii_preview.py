import sys
from PIL import Image
import numpy as np
p=sys.argv[1]; cols=int(sys.argv[2]) if len(sys.argv)>2 else 100
im=Image.open(p).convert("L").resize((cols,int(cols*Image.open(p).height/Image.open(p).width*0.5)))
a=np.asarray(im).astype(int)
chars=" .:-=+*#%@"
for row in a:
    print("".join(chars[min(9,int(v/256*10))] for v in row))
