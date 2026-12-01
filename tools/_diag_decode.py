from pathlib import Path
log=Path(r"D:\shift-pixel\.tmp_asset.log")
raw=log.read_bytes()
txt=raw.decode("utf-16",errors="replace") if raw[:2] in (b"\xff\xfe",b"\xfe\xff") else raw.decode("utf-8",errors="replace")
payloads=[l for l in txt.splitlines() if l.startswith("PAYLOAD ")]
print("payload lines:",len(payloads))
names=[p[8:].split(" ",1)[0] for p in payloads]
print("first 8:",names[:8])
print("last 8:",names[-8:])
from collections import Counter
c=Counter(n.rsplit("_",1)[0] for n in names)
print("asset types:",len(c))
for k,v in sorted(c.items()): print(f"  {k:16s} {v}")
