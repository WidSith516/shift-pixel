from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\graybox_3d_view.gd")
src = p.read_text(encoding="utf-8")
old = 'var pbr_for={"floor":"linoleum","wall":"plaster","trim":"concrete","corridor":"linoleum","stair":"steel","door":"painted_steel","buffer":"concrete"}'
new = '# material_library 的 key 是材质族名：concrete/wall/floor/steel/paint/cloth/paper/rubber\nvar pbr_for={"floor":"floor","wall":"wall","trim":"concrete","corridor":"floor","stair":"steel","door":"paint","buffer":"concrete"}'
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("mapping fixed")
else:
    print("NOT FOUND")
