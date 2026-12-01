from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_design_v2.py")
src = p.read_text(encoding="utf-8")
old = "if(e.key==='ArrowLeft'){{e.preventDefault();show(cur-1);}}"
if old in src:
    src = src.replace(old, old + "\n  if(e.key==='Tab'){{e.preventDefault();railToggle.click();}}", 1)
    p.write_text(src, encoding="utf-8")
    print("tab key added")
else:
    # 试另一种引号
    old2 = "if(e.key==='ArrowLeft'){e.preventDefault();show(cur-1);}"
    if old2 in src:
        src = src.replace(old2, old2 + "\n  if(e.key==='Tab'){e.preventDefault();railToggle.click();}", 1)
        p.write_text(src, encoding="utf-8")
        print("tab key added (v2)")
    else:
        print("NOT FOUND")
