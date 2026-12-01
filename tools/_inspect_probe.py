import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_probe.gd")
s = p.read_text(encoding="utf-8")
print("len lines", len(s.splitlines()))
i = s.find('	print("RT SKIP | render (headless)")')
print("---- around headless skip ----")
print(s[max(0, i - 400):i + 400])
