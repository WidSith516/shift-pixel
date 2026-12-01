from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\asset_render.gd")
src = p.read_text(encoding="utf-8")
old = '''		{"id": "table", "label": "几", "parts": LIB.table(0.9, 0.9, 0.72, 17, 0.4), "span": Vector3(1.0, 0.85, 1.0)},
	]'''
new = '''		{"id": "table", "label": "几", "parts": LIB.table(0.9, 0.9, 0.72, 17, 0.4), "span": Vector3(1.0, 0.85, 1.0)},
		{"id": "door_frame", "label": "门框", "parts": LIB.door_frame(1.0, 2.1, 0.12, 21, 0.45), "span": Vector3(1.5, 2.3, 0.4)},
		{"id": "window_frame", "label": "窗", "parts": LIB.window_frame(1.4, 1.2, 0.10, 22, 0.4), "span": Vector3(1.6, 1.4, 0.3)},
		{"id": "stair_flight", "label": "楼梯", "parts": LIB.stair_flight(8, 2.0, 0.18, 0.28, 23, 0.55), "span": Vector3(2.1, 2.0, 2.6)},
		{"id": "ceiling_lamp", "label": "吊灯", "parts": LIB.ceiling_lamp(24, 0.25), "span": Vector3(0.6, 0.5, 0.6)},
		{"id": "pipe_run", "label": "管道", "parts": LIB.pipe_run(2.4, 25, 0.4), "span": Vector3(2.5, 0.4, 0.3)},
		{"id": "vent", "label": "通风口", "parts": LIB.vent(0.6, 0.35, 26), "span": Vector3(0.7, 0.5, 0.2)},
		{"id": "bucket", "label": "水桶", "parts": LIB.bucket(31, 0.5), "span": Vector3(0.45, 0.5, 0.45)},
		{"id": "crate", "label": "木箱", "parts": LIB.crate(32, 0.45), "span": Vector3(0.55, 0.55, 0.55)},
		{"id": "laundry", "label": "衣物堆", "parts": LIB.laundry(33, 0.6), "span": Vector3(0.45, 0.35, 0.4)},
		{"id": "paper_stack", "label": "纸堆", "parts": LIB.paper_stack(34, 0.3), "span": Vector3(0.5, 0.2, 0.55)},
		{"id": "toolbox", "label": "工具箱", "parts": LIB.toolbox(35, 0.5), "span": Vector3(0.45, 0.35, 0.35)},
		{"id": "cup", "label": "水杯", "parts": LIB.cup(36, 0.4), "span": Vector3(0.2, 0.2, 0.2)},
	]'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("render list extended")
else:
    print("ANCHOR NOT FOUND")
