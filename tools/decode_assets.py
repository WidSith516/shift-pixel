import base64, json, re
from pathlib import Path
log = Path(r"D:\shift-pixel\.tmp_asset.log")
raw = log.read_bytes()
txt = raw.decode("utf-16", errors="replace") if raw[:2] in (b"\xff\xfe", b"\xfe\xff") else raw.decode("utf-8", errors="replace")
txt = txt.replace("\r\n", "\n").replace("\r", "\n")
out = Path(r"D:\shift-pixel\deliverables\assets_v1")
out.mkdir(parents=True, exist_ok=True)
n = 0
idx = {}
for line in txt.split("\n"):
    line = line.strip()
    if not line.startswith("PAYLOAD "):
        continue
    rest = line[8:]
    parts = rest.split(" ", 1)
    if len(parts) != 2:
        continue
    name, b64 = parts
    try:
        d = base64.b64decode(b64)
    except Exception as e:
        print("decode fail", name, e)
        continue
    if len(d) < 200:
        continue
    (out / f"{name}.png").write_bytes(d)
    idx[name] = len(d)
    n += 1
print("wrote", n, "images")
json.dump(idx, open(out/"index.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
