import json, pathlib, datetime

src = pathlib.Path(r"D:\shift-pixel\deliverables\SHIFT_第二阶段PCG图数据契约_v0.2.json")
dst = pathlib.Path(r"D:\shift-pixel\deliverables\SHIFT_第二阶段PCG图数据契约_v0.3.json")
d = json.loads(src.read_text(encoding="utf-8"))

d["contract_revision"] = 3
d["status"] = "locked_renderer_contract_implemented_graybox__v3_generator"
d["generator_version"] = "room-graph-v3.0"
d["supersedes"] = "SHIFT_第二阶段PCG图数据契约_v0.2.json"
d["revised_at"] = "2026-11-10"
d["revision_note"] = (
    "v3 生成器（分区组团）已上线，v0.2 契约里的走廊枚举与固定数量失效。"
    "v0.3 只做三件事：①把 corridors[].kind 枚举扩到实际产出；②走廊/热区数量改为区间并给出实测值；"
    "③把 clusters/open_areas 纳入顶层必需字段。坐标、单位、外壳、导航精度一律未改。"
)

d["contract"]["corridors"]["kind_enum"] = ["ring", "spur", "lane", "cross", "spine", "link", "core"]
d["contract"]["corridors"]["count_rule"] = "11–18（随 Seed 与组团数量变化；seed 20261108 = 15）"
d["contract"]["corridors"]["rule"] = (
    "room lists/edges attach to corridor nodes; public path may never use another functional room as a corridor; "
    "每条走廊必须 two-edge-connected（验证器 corridor_not_two_edge_connected）"
)
d["contract"]["hotspots"]["count_rule"] = "21–28（每个主要房一个 + 开放区域；seed 20261108 = 25）"
d["top_level_required"] = list(dict.fromkeys(d["top_level_required"] + ["clusters", "open_areas"]))

d["spatial_intent"]["floor_1"] = (
    "12 major rooms: 11 perimeter functions plus common_court; 主脊 + 双 lane + 两道横廊 + 端部连接构成可绕行回环；"
    "3–5 个组团围绕 lane 上的开放核心，组团内含 2–3 间功能房。"
)
d["spatial_intent"]["floor_2"] = (
    "8 single-door private rooms paired into four controlled thresholds; 外周环廊（ring）覆盖四边；"
    "private room nodes are public-path endpoints."
)
d["spatial_intent"]["pcg_variation"] = (
    "Seed 改变：组团数量与位置、房间档位分配、半米级尺寸、门偏移、家具图案；"
    "300 Seed 扫描得到 300 个不同房间尺寸签名（非模板旋转）。"
)

d["verified"] = {
    "sweep": {"seeds": 300, "seed_start": 1000, "failures": 0, "unique_room_signatures": 300,
              "evidence": "deliverables/regression/phase2_property_sweep.log"},
    "probe": {"passes": 129, "failures": 0, "evidence": "deliverables/regression/room_graph_probe.log"},
    "seed_20261108": {"rooms": 24, "major": 20, "doors": 24, "corridors": 15, "stairs": 2,
                      "obstacles": 36, "hotspots": 25, "valid": True},
    "fixed_in_this_revision": [
        "seed 1140 room_overlap:lounge:movement —— 行内放置未避让侧带大房，已加让位与回退",
        "seed 1088/1283 hotspot_grid_solid:hotspot_storage —— 热区落在实心格，已加 2.5m 内就近吸附",
    ],
}
d["not_claimed"] = (
    "architectural code certification, ADA compliance, visual asset sign-off, "
    "or v0.3 gameplay compatibility with eight residents"
)

dst.write_text(json.dumps(d, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print("wrote", dst, dst.stat().st_size)
