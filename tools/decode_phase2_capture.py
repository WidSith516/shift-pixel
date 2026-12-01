import base64, re, sys
from pathlib import Path
src = Path(sys.argv[1])
out = Path(r"D:\shift-pixel\deliverables\screenshots_v0.4\godot")
out.mkdir(parents=True, exist_ok=True)
text = src.read_text(encoding="utf-8-sig", errors="replace")
blocks = re.findall(r"PNG_BEGIN (\S+)\r?\n([A-Za-z0-9+/=\r\n]+?)PNG_END", text, re.S)
for label, payload in blocks:
    data = base64.b64decode(re.sub(r"\s+", "", payload))
    p = out / f"{label}.png"
    p.write_bytes(data)
    print(f"{label}.png {len(data)} bytes")
print("blocks", len(blocks))
