import base64, hashlib
from pathlib import Path
log=Path(r"D:\shift-pixel\.tmp_uirender.log")
raw=log.read_bytes()
txt=raw.decode("utf-16",errors="replace") if raw[:2] in (b"\xff\xfe",b"\xfe\xff") else raw.decode("utf-8",errors="replace")
txt=txt.replace("\r\n","\n")
out=Path(r"D:\shift-pixel\deliverables\screenshots_v0.4\tabs"); out.mkdir(parents=True,exist_ok=True)
h={}
for line in txt.split("\n"):
    if line.startswith("PAYLOAD "):
        rest=line[8:]; parts=rest.split(" ",1)
        if len(parts)!=2: continue
        name,b64=parts
        d=base64.b64decode(b64)
        (out/f"{name}.png").write_bytes(d)
        h[name]=hashlib.sha256(d).hexdigest()[:12]
        print(f"{name}.png {len(d)} sha={h[name]}")
uniq=len(set(h.values()))
print("unique hashes:",uniq,"of",len(h))
