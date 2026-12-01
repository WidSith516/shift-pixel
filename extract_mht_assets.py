from pathlib import Path
from PIL import Image, ImageDraw
import base64
import re

source = Path(r"C:\Users\admin\Downloads\LOBO(1771623928).mht")
out = Path(r"D:\shift-pixel\mht_assets")
out.mkdir(parents=True, exist_ok=True)
raw = source.read_bytes()
items = []
# Split MIME parts as bytes because embedded binary media is not valid ASCII.
boundary_match = re.search(rb'boundary="([^"]+)"', raw[:2048], re.I)
boundary = boundary_match.group(1) if boundary_match else b"------=_NextPart_EB7B1B24_8CDF_4f9d_B612.283FF4888D42"
for part in raw.split(boundary):
    header, sep, payload = part.partition(b"\r\n\r\n")
    if not sep:
        header, sep, payload = part.partition(b"\n\n")
    if not sep or b"image/" not in header.lower():
        continue
    h = header.decode("latin1", errors="ignore")
    ctype_match = re.search(r"Content-Type:\s*(image/[^\r\n;]+)", h, re.I)
    loc_match = re.search(r"Content-Location:\s*([^\r\n]+)", h, re.I)
    if not ctype_match or not loc_match:
        continue
    ctype, loc = ctype_match.group(1).lower(), loc_match.group(1).strip()
    payload = payload.strip().split(b"\r\n--")[0].strip()
    try:
        data = base64.b64decode(re.sub(rb"\s+", b"", payload), validate=False)
    except Exception:
        continue
    if not data:
        continue
    stem = Path(loc).stem.strip("{}")
    ext = {"image/jpeg": ".jpg", "image/png": ".png", "image/gif": ".gif"}.get(ctype, ".bin")
    path = out / f"{stem}{ext}"
    path.write_bytes(data)
    items.append((loc, str(path), ctype, len(data)))

(out / "manifest.tsv").write_text("source_reference\tfile\tmime\tbytes\n" + "".join(f"{a}\t{Path(b).name}\t{c}\t{d}\n" for a,b,c,d in items), encoding="utf-8")

# Build a labeled contact sheet for rapid visual review of all image parts.
thumbs = []
for loc, filename, ctype, size in items:
    try:
        im = Image.open(filename).convert("RGB")
        im.thumbnail((260, 170))
        tile = Image.new("RGB", (280, 220), "white")
        x = (280 - im.width) // 2
        y = 8 + (170 - im.height) // 2
        tile.paste(im, (x,y))
        d = ImageDraw.Draw(tile)
        d.text((8, 183), Path(filename).name[:36], fill="black")
        d.text((8, 199), f"{ctype} | {size} B", fill="#444")
        thumbs.append(tile)
    except Exception:
        pass
cols = 4
rows = (len(thumbs) + cols - 1) // cols
if rows:
    sheet = Image.new("RGB", (cols*280, rows*220), "#dddddd")
    for i, tile in enumerate(thumbs):
        sheet.paste(tile, ((i%cols)*280, (i//cols)*220))
    sheet.save(out / "contact_sheet.jpg", quality=88)
print(f"extracted={len(items)} readable_thumbnails={len(thumbs)} directory={out}")
