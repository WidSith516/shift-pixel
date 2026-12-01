import pathlib
import re

p = list(pathlib.Path(r"D:\shift-pixel\deliverables").glob("*分形候选*.html"))[0]
s = p.read_text(encoding="utf-8")
print("file", p.name, p.stat().st_size, "bytes")
print("img tags", len(re.findall(r"<img ", s)))
print("base64 payloads", len(re.findall(r"data:image/png;base64,", s)))
print("has nav", "<nav>" in s)
for sec in re.findall(r'<section class="card[^"]*" id="([^"]+)"', s):
    print("  card", sec)