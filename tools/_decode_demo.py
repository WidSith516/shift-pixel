import base64, hashlib
from pathlib import Path
log=Path(r"D:\shift-pixel\.tmp_demo.log")
raw=log.read_bytes()
txt=raw.decode("utf-16",errors="replace") if raw[:2] in (b"\xff\xfe",b"\xfe\xff") else raw.decode("utf-8",errors="replace")
txt=txt.replace("\r\n","\n")
out=Path(r"D:\shift-pixel\deliverables\screenshots_v0.4\demo"); out.mkdir(parents=True,exist_ok=True)
h={}
for line in txt.split("\n"):
    if line.startswith("PAYLOAD "):
        parts=line[8:].split(" ",1)
        if len(parts)!=2: continue
        name,b64=parts
        d=base64.b64decode(b64)
        (out/f"{name}.png").write_bytes(d)
        h[name]=hashlib.sha256(d).hexdigest()[:10]
        print(f"{name}.png {len(d)} {h[name]}")
print("unique:",len(set(h.values())),"of",len(h))
