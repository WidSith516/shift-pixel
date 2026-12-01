import base64
import collections
import pathlib
import re

p = pathlib.Path(r"D:\shift-pixel\deliverables\SHIFT_资产与实机目视确认.html")
s = p.read_text(encoding="utf-8", errors="replace")
print("size", len(s))
uris = re.findall(r"data:image/(png|jpeg|jpg|webp);base64,([A-Za-z0-9+/=]+)", s)
print("data uris", len(uris))
print(collections.Counter([u[0] for u in uris]))
print("external img refs", len(re.findall(r'<img [^>]*src="(?!data:)', s)))

out = pathlib.Path(r"D:\shift-pixel\_scratch\refs")
out.mkdir(parents=True, exist_ok=True)
saved = []
for i, (ext, b64) in enumerate(uris):
    try:
        raw = base64.b64decode(b64)
    except Exception:
        continue
    fp = out / f"ref_{i:02d}.{ 'jpg' if ext in ('jpeg','jpg') else ext }"
    fp.write_bytes(raw)
    saved.append((fp.name, len(raw)))
print("saved", len(saved))
for n, sz in saved[:20]:
    print(" ", n, sz)