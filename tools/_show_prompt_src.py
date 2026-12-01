from pathlib import Path
src = Path(r"D:\shift-pixel\prototype\dynamic_response.gd").read_text(encoding="utf-8")
i = src.find("var prompt := ")
print(src[i:i+1400])
