from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_design_v2.py")
src = p.read_text(encoding="utf-8")
# 修复被插入的 Tab 行（f-string 中需要双大括号）
src = src.replace(
"if(e.key==='ArrowLeft'){e.preventDefault();show(cur-1);}\n  if(e.key==='Tab'){e.preventDefault();railToggle.click();}",
"if(e.key==='ArrowLeft'){{e.preventDefault();show(cur-1);}}\n  if(e.key==='Tab'){{e.preventDefault();railToggle.click();}}")
p.write_text(src, encoding="utf-8")
print("fixed")
