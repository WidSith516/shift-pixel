import base64
import pathlib
import re

log = pathlib.Path(r"D:\shift-pixel\deliverables\d3d.out.log")
text = log.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
m = re.search(r"PAYLOAD diag3d ([A-Za-z0-9+/=]+)", text)
raw = base64.b64decode(m.group(1))
print("payload bytes:", len(raw), "sha:", __import__("hashlib").sha256(raw).hexdigest()[:12])
out = pathlib.Path(r"D:\shift-pixel\deliverables\_diag_3d.png")
out.write_bytes(raw)
print("written", out.stat().st_size)