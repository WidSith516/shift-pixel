from pathlib import Path
base=Path(r"D:\shift-pixel\deliverables\SHIFT_Web_v0.4")
# Godot HTML5 常请求的名字
cands=["index.js","index.side.wasm","index.worker.js","godot.side.wasm","index.audio.worklet.js","index.audio.position.worklet.js","index.pck","index.wasm","favicon.ico","apple-touch-icon.png"]
for c in cands:
    print(f'{c:34s} {"OK" if (base/c).exists() else "MISSING"}')
