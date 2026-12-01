import pathlib, re

h = pathlib.Path(r"D:\shift-pixel\deliverables\maker_pat_page_now.html").read_text(
    encoding="utf-8", errors="replace")
print("len", len(h))
print("forms:", re.findall(r"<form[^>]*>", h))
print("method attrs:", re.findall(r'method="[^"]*"', h))
print("has #app:", 'id="app"' in h, "has #root:", 'id="root"' in h)
print("scripts:", re.findall(r"<script[^>]*>", h))
body = h[h.find("<body"):]
print("BODY:", body[:500])
print("--- noscript ---")
print(re.findall(r"<noscript>.*?</noscript>", h, re.S))