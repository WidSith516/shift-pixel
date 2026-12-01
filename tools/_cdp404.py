import json,subprocess,os,time
from pathlib import Path
# 用 cdp_shot 的 console 捕获已含 LOG error，改用直接请求方式查目录里没有的引用
html=Path(r"D:\shift-pixel\deliverables\SHIFT_Web_v0.4\index.html").read_text(encoding="utf-8")
import re
refs=set(re.findall(r'(?:src|href)="([^"]+)"',html))
print("refs in html:",sorted(refs))
base=Path(r"D:\shift-pixel\deliverables\SHIFT_Web_v0.4")
for r in sorted(refs):
    if r.startswith("data:") or r.startswith("http") or r.startswith("#"): continue
    print(f'  {r:34s} {"OK" if (base/r).exists() else "MISSING"}')
# Godot 还可能请求 .wasm.js / .pck / worklet，按 basename 列出目录里所有 js
print("js files:",[p.name for p in base.glob("*.js")])
