from pathlib import Path
src = Path(r"D:\shift-pixel\prototype\dynamic_response.gd").read_text(encoding="utf-8")
for w in ["抑郁","焦虑","障碍","诊断","症状","创伤后应激"]:
    if w in src:
        # 找上下文
        i = src.find(w)
        print(f"{w}: ...{src[max(0,i-60):i+40]}...")
