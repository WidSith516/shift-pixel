from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_asset_catalog.py")
src = p.read_text(encoding="utf-8")
old = '''    {"id": "table", "label": "几", "en": "table", "blocks": 31,
     "note": "桌面 4 / 4 腿 / 撑 2 / 桌面物 6 / 磨损 3 / 拼接 4 / 脚垫 4 / 钉 4",
     "use": "公共厅、会客、阅读"},
]'''
new = '''    {"id": "table", "label": "几", "en": "table", "blocks": 31,
     "note": "桌面 4 / 4 腿 / 撑 2 / 桌面物 6 / 磨损 3 / 拼接 4 / 脚垫 4 / 钉 4",
     "use": "公共厅、会客、阅读"},
    {"id": "door_frame", "label": "门框", "en": "door_frame", "blocks": 16,
     "note": "两侧立柱各 3 / 上楣 3 / 门槛 / 铰链 2 / 把手 / 门牌",
     "use": "所有房间门洞", "group": "structure"},
    {"id": "window_frame", "label": "窗", "en": "window_frame", "blocks": 14,
     "note": "上下框 / 左右框 / 竖梃 2 / 横档 2 / 玻璃 4 / 窗台 / 把手",
     "use": "外墙、走廊尽端", "group": "structure"},
    {"id": "stair_flight", "label": "楼梯", "en": "stair_flight", "blocks": 21,
     "note": "踏步 8 / 侧板 2 / 扶手立柱 4 / 扶手 3 / 防滑条 4",
     "use": "两层之间", "group": "structure"},
    {"id": "ceiling_lamp", "label": "吊灯", "en": "ceiling_lamp", "blocks": 8,
     "note": "灯座 / 吊杆 / 灯罩框 4 / 灯管 2",
     "use": "所有房间顶部", "group": "structure"},
    {"id": "pipe_run", "label": "管道", "en": "pipe_run", "blocks": 14,
     "note": "主管 6 / 法兰 3 / 支架 4 / 阀门",
     "use": "维护间、净水间", "group": "structure"},
    {"id": "vent", "label": "通风口", "en": "vent", "blocks": 13,
     "note": "框 4 / 叶片 8 / 滤网",
     "use": "走廊、维护间", "group": "structure"},
    {"id": "bucket", "label": "水桶", "en": "bucket", "blocks": 10,
     "note": "桶身 6 / 桶口 / 提手 2 / 水面",
     "use": "净水间（水）", "group": "clutter", "resource": "water"},
    {"id": "crate", "label": "木箱", "en": "crate", "blocks": 15,
     "note": "底面 4 / 角柱 4 / 标签 2 / 捆扎 3",
     "use": "储物间（食材/零件）", "group": "clutter", "resource": "food / parts"},
    {"id": "laundry", "label": "衣物堆", "en": "laundry", "blocks": 5,
     "note": "5 件折叠衣物，随机偏移",
     "use": "私室、洗衣角", "group": "clutter", "resource": "cloth"},
    {"id": "paper_stack", "label": "纸堆", "en": "paper_stack", "blocks": 10,
     "note": "8 叠纸 / 2 散页",
     "use": "档案室（记录）", "group": "clutter", "resource": "records"},
    {"id": "toolbox", "label": "工具箱", "en": "toolbox", "blocks": 12,
     "note": "箱体 4 / 盖 2 / 提手 / 锁扣 2 / 工具露出 3",
     "use": "维护间（工具）", "group": "clutter", "resource": "tool"},
    {"id": "cup", "label": "水杯", "en": "cup", "blocks": 6,
     "note": "杯身 4 / 水面 / 把手",
     "use": "配给台（水）", "group": "clutter", "resource": "water"},
]'''
if old in src:
    src = src.replace(old, new, 1)
    # 分组渲染
    src = src.replace('''    cards = []
    for a in ASSETS:''', '''    groups = [("furniture", "家具（7 类）"), ("structure", "建筑构件（6 类）"), ("clutter", "生活杂物（6 种，资源点视觉载体）")]
    cards = []
    for a in ASSETS:''')
    p.write_text(src, encoding="utf-8")
    print("catalog extended")
else:
    print("ANCHOR NOT FOUND")
