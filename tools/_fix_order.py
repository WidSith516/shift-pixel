from pathlib import Path
h=Path(r"D:\shift-pixel\deliverables\design2\defenses.html").read_text(encoding="utf-8")
# 找到注入的两行和后续的 const SCREEN_ICONS 行
import re
lines=h.split("\n")
# 找出 window.__ICONS__ 与 const SCREEN_ICONS 的位置
i_win = next(i for i,l in enumerate(lines) if "window.__ICONS__" in l)
i_const = next(i for i,l in enumerate(lines) if l.strip().startswith("const SCREEN_ICONS"))
print("win line",i_win,"const line",i_const)
# 把 const 的赋值改成已经存在的变量
lines[i_const] = "const SCREEN_ICONS = window.__ICONS__;"
if i_const+1 < len(lines) and "SCREEN_TITLES" in lines[i_const+1]:
    lines[i_const+1] = "const SCREEN_TITLES = window.__TITLES__;"
# 移除重复定义（如果 const 在 win 之前）
if i_const < i_win:
    print("ORDER PROBLEM: const before window")
    # 删除 const 两行
    del lines[i_const:i_const+2]
h="\n".join(lines)
Path(r"D:\shift-pixel\deliverables\design2\defenses.html").write_text(h,encoding="utf-8")
print("fixed")
