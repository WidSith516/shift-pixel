from pathlib import Path
h=Path(r"D:\shift-pixel\deliverables\design2\defenses.html").read_text(encoding="utf-8")
i=h.find("<script>")
seg=h[i:i+1600]
# 截掉超长的 icons 内容
import re
seg=re.sub(r'window\.__ICONS__ = \[.*?\];', 'window.__ICONS__ = [...];', seg, flags=re.S)
Path(r"D:\shift-pixel\.tmp_script.txt").write_text(seg,encoding="utf-8")
print("written")
