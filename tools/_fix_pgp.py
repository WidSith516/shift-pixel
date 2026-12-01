from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\psyche_graph_probe.gd")
src = p.read_text(encoding="utf-8")
src = src.replace('	check(float(h_mid.hex) != "", "mid_has_hex")', '	check(str(h_mid.hex) != "", "mid_has_hex")')
p.write_text(src, encoding="utf-8")
print("fixed")
