from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_web_package.py")
src = p.read_text(encoding="utf-8")
old = '    html = html.replace("<body>", "<body>" + nav)'
new = '''    html = html.replace("<body>", "<body>" + nav)
    # favicon：浏览器会自动请求，不提供会在控制台留一条无害的 404
    html = html.replace("</head>", '<link rel="icon" type="image/png" href="favicon.png"></head>')'''
if old not in src:
    print("ANCHOR NOT FOUND")
else:
    src = src.replace(old, new, 1)
    # 同时生成 favicon.png
    if "favicon.png" not in src:
        anchor = '    (OUT / "index.html").write_text(html, encoding="utf-8")'
        add = '''    # 1x1 深色 favicon，避免浏览器 404
    import struct as _struct, zlib as _zlib
    def _chunk(t, d):
        c = t + d
        return _struct.pack(">I", len(d)) + c + _struct.pack(">I", _zlib.crc32(c) & 0xFFFFFFFF)
    _ihdr = _struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0)
    _idat = _zlib.compress(b"\\x00\\x0b\\x14\\x1a")
    _png = b"\\x89PNG\\r\\n\\x1a\\n" + _chunk(b"IHDR", _ihdr) + _chunk(b"IDAT", _idat) + _chunk(b"IEND", b"")
    (OUT / "favicon.png").write_bytes(_png)

''' + anchor
        src = src.replace(anchor, add, 1)
    p.write_text(src, encoding="utf-8")
    print("patched")
import ast
ast.parse(p.read_text(encoding="utf-8"))
print("python syntax OK")
