"""Register the user-selected hair and clothing assets into parts.json."""
import io
import json

P = r"prototype/data/avatar/parts.json"

HAIR = [
    {"id": "hair_crew_fade", "label": "寸头渐层", "shape": "fade", "length": 0.03,
     "volume": 0.03, "cover_ears": False, "cover_neck": False, "cover_face": 0.0,
     "desc": "两侧推短、顶部略长，帽檐下不翘", "sex": "any"},
    {"id": "hair_slick_back", "label": "后梳背头", "shape": "slick", "length": 0.04,
     "volume": 0.05, "cover_ears": False, "cover_neck": False, "cover_face": 0.0,
     "desc": "顶部向后压，露出额头与眉", "sex": "any"},
    {"id": "hair_side_part_long", "label": "侧分长发", "shape": "long", "length": 0.30,
     "volume": 0.09, "cover_ears": True, "cover_neck": True, "cover_face": 0.0,
     "desc": "侧分刘海 + 过肩直发", "sex": "female"},
    {"id": "hair_afro", "label": "蓬松卷", "shape": "afro", "length": 0.10,
     "volume": 0.13, "cover_ears": True, "cover_neck": False, "cover_face": 0.0,
     "desc": "半径大于头宽的球状体积", "sex": "any"},
    {"id": "hair_dreads", "label": "脏辫", "shape": "dreads", "length": 0.26,
     "volume": 0.07, "cover_ears": True, "cover_neck": True, "cover_face": 0.0,
     "desc": "4~6 条下垂辫束，带分隔", "sex": "any"},
    {"id": "hair_buzz_grey", "label": "花白寸头", "shape": "buzz", "length": 0.02,
     "volume": 0.02, "cover_ears": False, "cover_neck": False, "cover_face": 0.0,
     "desc": "极短 + 灰白挑染", "sex": "any"},
    {"id": "hair_twin_braids", "label": "双辫", "shape": "twin", "length": 0.24,
     "volume": 0.06, "cover_ears": True, "cover_neck": False, "cover_face": 0.0,
     "desc": "两侧各一条辫，垂到肩", "sex": "female"},
    {"id": "hair_undercut_pompadour", "label": "铲青背头", "shape": "pompadour",
     "length": 0.05, "volume": 0.06, "cover_ears": False, "cover_neck": False,
     "cover_face": 0.0, "desc": "两侧刮净 + 顶部前卷", "sex": "any"},
    {"id": "hair_shaved_scar", "label": "剃光带疤", "shape": "shaved", "length": 0.0,
     "volume": 0.0, "cover_ears": False, "cover_neck": False, "cover_face": 0.0,
     "desc": "光头 + 一道浅色疤", "sex": "any"},
    {"id": "hair_kerchief", "label": "方巾包头", "shape": "kerchief", "length": 0.03,
     "volume": 0.05, "cover_ears": True, "cover_neck": True, "cover_face": 0.0,
     "desc": "额前折角 + 后脑露短发", "sex": "any"},
    {"id": "hair_messy_medium", "label": "蓬乱中长", "shape": "messy", "length": 0.16,
     "volume": 0.09, "cover_ears": True, "cover_neck": False, "cover_face": 0.0,
     "desc": "不规则碎发遮耳", "sex": "any"},
    {"id": "hair_long_braid", "label": "长发编辫", "shape": "braid_long", "length": 0.34,
     "volume": 0.06, "cover_ears": True, "cover_neck": True, "cover_face": 0.0,
     "desc": "一条自后脑垂下的编发", "sex": "female"},
    {"id": "hair_half_up", "label": "半扎长发", "shape": "half_up", "length": 0.30,
     "volume": 0.08, "cover_ears": True, "cover_neck": True, "cover_face": 0.0,
     "desc": "上半束起、下半披肩", "sex": "female"},
]

CLOTH = [
    {"id": "cloth_labcoat", "label": "白大褂", "shade": "work_a", "thickness": 0.04,
     "sleeves": True, "length": "knee", "desc": "过膝开襟 + 内领"},
    {"id": "cloth_sweater", "label": "粗针毛衣", "shade": "work_c", "thickness": 0.05,
     "sleeves": True, "length": "hip", "desc": "领口松垮、袖口厚翻边"},
    {"id": "cloth_poncho", "label": "斗篷罩衫", "shade": "work_b", "thickness": 0.045,
     "sleeves": False, "length": "flare", "desc": "下摆喇叭形，侧缝开口"},
    {"id": "cloth_uniform", "label": "军装式制服", "shade": "work_e", "thickness": 0.04,
     "sleeves": True, "length": "hip", "desc": "肩章、双排扣、硬领"},
    {"id": "cloth_leather_apron", "label": "皮围裙", "shade": "work_e", "thickness": 0.05,
     "sleeves": False, "length": "thigh", "desc": "胸前皮兜、金属扣"},
    {"id": "cloth_scrubs", "label": "手术服", "shade": "work_d", "thickness": 0.03,
     "sleeves": False, "length": "hip", "desc": "短袖 V 领，单色"},
    {"id": "cloth_hoodie", "label": "连帽卫衣", "shade": "work_b", "thickness": 0.05,
     "sleeves": True, "length": "hip", "desc": "帽子在后颈堆叠，前口袋"},
    {"id": "cloth_shirt_rolled", "label": "卷袖衬衫", "shade": "work_c", "thickness": 0.03,
     "sleeves": True, "length": "hip", "desc": "袖子推到肘上，露小臂"},
    {"id": "cloth_quilted_vest", "label": "绗缝马甲", "shade": "work_d", "thickness": 0.045,
     "sleeves": False, "length": "chest", "desc": "菱格纹理、无袖"},
    {"id": "cloth_hi_vis", "label": "高可视工装", "shade": "work_a", "thickness": 0.04,
     "sleeves": True, "length": "hip", "desc": "反光条带、贴袋"},
    {"id": "cloth_cloak_patch", "label": "补丁斗篷", "shade": "work_e", "thickness": 0.05,
     "sleeves": False, "length": "flare", "desc": "下摆补丁块、破口"},
    {"id": "cloth_puffer", "label": "短羽绒", "shade": "work_d", "thickness": 0.06,
     "sleeves": True, "length": "hip", "desc": "横向分格鼓包"},
]


def add(doc: dict, key: str, items: list) -> int:
    bucket = doc.setdefault(key, [])
    have = {x.get("id") for x in bucket if isinstance(x, dict)}
    added = 0
    for it in items:
        if it["id"] not in have:
            bucket.append(it)
            added += 1
    return added


def main() -> None:
    doc = json.load(io.open(P, encoding="utf-8"))
    ah = add(doc, "hair", HAIR)
    ac = add(doc, "clothing", CLOTH)
    io.open(P, "w", encoding="utf-8", newline="\n").write(
        json.dumps(doc, ensure_ascii=False, indent=2))
    print("hair +%d total=%d | cloth +%d total=%d"
          % (ah, len(doc["hair"]), ac, len(doc["clothing"])))


if __name__ == "__main__":
    main()