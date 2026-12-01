from pathlib import Path
h=Path(r"D:\shift-pixel\deliverables\design2\defenses.html").read_text(encoding="utf-8")
# 检查关键样式是否存在
for cls in [".matrix",".tbar",".prow",".dgrid",".frow",".layer"]:
    print(cls, "OK" if cls in h else "MISSING")
