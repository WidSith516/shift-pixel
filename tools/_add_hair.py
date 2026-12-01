import json
from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\data\avatar\parts.json")
d = json.loads(p.read_text(encoding="utf-8"))

d["hair"] = [
    {"id":"hair_shaved","label":"剃短","shape":"cap","length":0.02,"volume":0.02,"cover_ears":False,"cover_neck":False,"cover_face":0.0,
     "desc":"贴头皮"},
    {"id":"hair_crop","label":"寸头","shape":"cap","length":0.05,"volume":0.05,"cover_ears":False,"cover_neck":False,"cover_face":0.0,
     "desc":"短硬"},
    {"id":"hair_part","label":"分头","shape":"split","length":0.08,"volume":0.09,"cover_ears":False,"cover_neck":False,"cover_face":0.05,
     "desc":"一侧分"},
    {"id":"hair_bowl","label":"盖碗","shape":"bowl","length":0.10,"volume":0.12,"cover_ears":True,"cover_neck":False,"cover_face":0.10,
     "desc":"齐耳"},
    {"id":"hair_long_straight","label":"长直","shape":"drape","length":0.34,"volume":0.08,"cover_ears":True,"cover_neck":True,"cover_face":0.15,
     "desc":"过肩直发"},
    {"id":"hair_long_wavy","label":"长卷","shape":"drape_wave","length":0.32,"volume":0.14,"cover_ears":True,"cover_neck":True,"cover_face":0.15,
     "desc":"波形"},
    {"id":"hair_ponytail","label":"马尾","shape":"tail_back","length":0.26,"volume":0.07,"cover_ears":True,"cover_neck":False,"cover_face":0.05,
     "desc":"后束"},
    {"id":"hair_bun","label":"发髻","shape":"bun","length":0.09,"volume":0.10,"cover_ears":False,"cover_neck":False,"cover_face":0.0,
     "desc":"盘起"},
    {"id":"hair_braid","label":"辫子","shape":"braid","length":0.30,"volume":0.06,"cover_ears":True,"cover_neck":False,"cover_face":0.05,
     "desc":"单辫"},
    {"id":"hair_curly","label":"卷毛","shape":"curly","length":0.12,"volume":0.18,"cover_ears":True,"cover_neck":False,"cover_face":0.10,
     "desc":"蓬松"},
    {"id":"hair_hood","label":"兜帽","shape":"hood","length":0.14,"volume":0.22,"cover_ears":True,"cover_neck":True,"cover_face":0.35,
     "desc":"遮住大半"},
    {"id":"hair_undercut","label":"两侧剃","shape":"undercut","length":0.10,"volume":0.11,"cover_ears":False,"cover_neck":False,"cover_face":0.05,
     "desc":"上长下短"},
    {"id":"hair_grey_streak","label":"花白","shape":"split","length":0.09,"volume":0.09,"cover_ears":False,"cover_neck":False,"cover_face":0.05,
     "desc":"混色"},
    {"id":"hair_tied_low","label":"低束","shape":"tail_low","length":0.22,"volume":0.06,"cover_ears":True,"cover_neck":True,"cover_face":0.0,
     "desc":"颈后"}
]

d["hair_colors"] = [
    {"id":"black","label":"黑","shade":"#2b2926","weight":3.0},
    {"id":"dark_brown","label":"深棕","shade":"#4a3a2c","weight":2.2},
    {"id":"brown","label":"棕","shade":"#6b5340","weight":1.6},
    {"id":"grey","label":"灰","shade":"#8a8a86","weight":1.4},
    {"id":"white","label":"白","shade":"#c9c6bc","weight":0.8},
    {"id":"auburn","label":"红棕","shade":"#7a4630","weight":0.7},
    {"id":"bleached","label":"漂白","shade":"#d6cba8","weight":0.4}
]

d["body_dims"] = {
    "note": "四维度三档自由组合，不做二元绑定。数值是相对基准的倍率。",
    "shoulder_width": [
        {"id":"sw_narrow","label":"窄肩","mult":0.86},
        {"id":"sw_mid","label":"中肩","mult":1.00},
        {"id":"sw_broad","label":"宽肩","mult":1.14}
    ],
    "hip_width": [
        {"id":"hw_narrow","label":"窄髂","mult":0.88},
        {"id":"hw_mid","label":"中髂","mult":1.00},
        {"id":"hw_broad","label":"宽髂","mult":1.12}
    ],
    "chest_depth": [
        {"id":"cd_flat","label":"薄胸","mult":0.82},
        {"id":"cd_mid","label":"中胸","mult":1.00},
        {"id":"cd_deep","label":"厚胸","mult":1.18}
    ],
    "limb_girth": [
        {"id":"lg_thin","label":"细肢","mult":0.86},
        {"id":"lg_mid","label":"中肢","mult":1.00},
        {"id":"lg_thick","label":"粗肢","mult":1.16}
    ]
}

p.write_text(json.dumps(d, ensure_ascii=False, indent=2), encoding="utf-8")
print("hair:", len(d["hair"]), "colors:", len(d["hair_colors"]), "dims:", len(d["body_dims"])-1)
