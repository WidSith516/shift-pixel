import struct,sys,hashlib
from pathlib import Path
p=Path(sys.argv[1]); b=p.read_bytes()
assert b[:4]==b"GDPC"
count=struct.unpack("<I",b[0x60:0x64])[0]
cur=0x64; names=[]
for _ in range(count):
    nl=struct.unpack("<I",b[cur:cur+4])[0]; cur+=4
    name=b[cur:cur+nl].decode(); cur+=nl
    off,size=struct.unpack("<QQ",b[cur:cur+16]); cur+=16
    dig=b[cur:cur+16]; cur+=16+4
    names.append(name)
print("count",count,"bytes",len(b))
for n in names:
    if any(k in n for k in ("room_graph","graybox","project.binary","project.godot","tests/","main.tscn")): print(n)
