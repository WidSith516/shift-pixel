from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\dynamic_response.gd")
src = p.read_text(encoding="utf-8")
old = "2. 你不能使用临床诊断词汇（抑郁、焦虑、障碍、诊断、症状等）。你只能描述自己的感受与打算。"
new = "2. 你不能使用任何临床诊断词汇或病理化标签。你只能描述自己的感受与打算，不给自己或别人贴标签。"
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("prompt rule fixed")
else:
    print("NOT FOUND")
