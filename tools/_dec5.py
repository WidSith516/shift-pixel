import base64
from pathlib import Path
raw=Path(r"D:\shift-pixel\.tmp_demo5.log").read_bytes()
txt=raw.decode("utf-16",errors="replace") if raw[:2] in (b"\xff\xfe",b"\xfe\xff") else raw.decode("utf-8",errors="replace")
txt=txt.replace("\r\n","\n")
out=Path(r"D:\shift-pixel\deliverables\screenshots_v0.4\demo")
for line in txt.split("\n"):
    if line.startswith("PAYLOAD panel_psyche "):
        (out/"panel_psyche.png").write_bytes(base64.b64decode(line.split(" ",2)[2]))
        print("ok")
