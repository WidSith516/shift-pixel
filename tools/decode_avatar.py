import base64
from pathlib import Path
log=Path(r"D:\shift-pixel\.tmp_avatar.log")
raw=log.read_bytes()
txt=raw.decode("utf-16",errors="replace") if raw[:2] in (b"\xff\xfe",b"\xfe\xff") else raw.decode("utf-8",errors="replace")
out=Path(r"D:\shift-pixel\deliverables\screenshots_v0.4\entry"); out.mkdir(parents=True,exist_ok=True)
n=0
for line in txt.replace("\r\n","\n").split("\n"):
    if line.startswith("PAYLOAD "):
        rest=line[8:]; parts=rest.split(" ",1)
        if len(parts)!=2: continue
        name,b64=parts
        d=base64.b64decode(b64)
        (out/f"{name}.png").write_bytes(d)
        print(f"{name}.png {len(d)}"); n+=1
print("blocks",n)
