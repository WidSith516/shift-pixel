import sys
sys.path.insert(0, r"D:\shift-pixel\tools")
from build_design_v2 import BASE_CSS
i1 = BASE_CSS.find("#rail{")
i2 = BASE_CSS.find("#rail.collapsed{")
print("base rail at", i1, "collapsed at", i2)
print("collapsed after base?", i2 > i1)
# 检查是否有其他 #rail 定义在后面
import re
for m in re.finditer(r'#rail[^\n]*\{', BASE_CSS):
    print(m.start(), m.group(0))
