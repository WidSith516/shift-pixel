import pathlib
import struct
import zlib
import subprocess

# 直接把 3D 渲染结果存成 PNG，检查到底有多少颜色（判断是不是真的没光照）
GODOT = r"D:\saint_ruin\tools\godot\godot_console.exe"
probe = pathlib.Path(r"D:\shift-pixel\prototype\tests\_diag_3d_dump.gd")
probe.write_text('''extends SceneTree
const LAYOUT = preload("res://psyche_graph_3d.gd")
const VIEW = preload("res://psyche_graph_3d_view.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(0)
		return
	root.size = Vector2i(900, 640)
	var layout = LAYOUT.new()
	var ev: Array = []
	for i in range(10):
		ev.append({"id": "ev_%d" % i, "dim": i % 4, "weight": 0.7, "age": float(i) / 10.0})
	var defs: Array = [{"id": "d_0", "dim": 1, "intensity": 0.8}]
	var rels: Array = [{"id": "r_0", "dim_a": 0, "dim_b": 2, "weight": 0.7}]
	var spec: Dictionary = layout.build({"dimensions": [0.9, 0.7, 0.8, 0.6],
		"evidence": ev, "defenses": defs, "relations": rels})
	var vp := SubViewport.new()
	vp.size = Vector2i(900, 640)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	vp.add_child(view)
	await process_frame
	view.build(spec)
	view.autorotate = false
	for i in range(40):
		await process_frame
	var img: Image = vp.get_texture().get_image()
	img.save_png("D:/shift-pixel/deliverables/_diag_3d.png")
	print("saved, size=", img.get_width(), "x", img.get_height())
	quit(0)
''', encoding="utf-8")

r = subprocess.run([GODOT, "--path", r"D:\shift-pixel\prototype", "--resolution", "1600x1000",
                    "--script", "res://tests/_diag_3d_dump.gd"],
                   capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=180)
print(r.stdout[-400:])
print("ERR", (r.stderr or "")[-300:])

# 分析
p = pathlib.Path(r"D:\shift-pixel\deliverables\_diag_3d.png")
if p.exists():
    raw = p.read_bytes()
    pos, idat, w, h, ct = 8, b"", 0, 0, 6
    while pos < len(raw):
        ln = struct.unpack(">I", raw[pos:pos + 4])[0]
        typ = raw[pos + 4:pos + 8]
        ch = raw[pos + 8:pos + 8 + ln]
        if typ == b"IHDR":
            w, h, _bd, ct = struct.unpack(">IIBB", ch[:10])
        elif typ == b"IDAT":
            idat += ch
        pos += 12 + ln
    data = zlib.decompress(idat)
    bpp = 4 if ct == 6 else 3
    stride = w * bpp
    prev = bytearray(stride)
    colors = {}
    lum = []
    for y in range(h):
        f = data[y * (stride + 1)]
        line = bytearray(data[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b) & 255
            elif f == 3:
                line[x] = (line[x] + ((a + b) >> 1)) & 255
            elif f == 4:
                pp = a + b - c
                pa, pb, pc = abs(pp - a), abs(pp - b), abs(pp - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        prev = line
        if y % 2 == 0:
            for x in range(0, stride, bpp * 2):
                r0, g0, b0 = line[x], line[x + 1], line[x + 2]
                colors[(r0 // 8, g0 // 8, b0 // 8)] = 1
                lum.append((0.2126 * r0 + 0.7152 * g0 + 0.0722 * b0) / 255)
    print(f"PNG {w}x{h} unique_colors={len(colors)} lum_min={min(lum):.3f} "
          f"lum_max={max(lum):.3f} lum_mean={sum(lum)/len(lum):.3f}")
