import json
from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\data\psyche\defenses.json")
d = json.loads(p.read_text(encoding="utf-8"))

# 为每种防御补 target / triggers / protects
targets = {
    "intellectualizing": ("any_authority", ["被问感受","有人表达强烈情绪","自己快要哭"], ["被看见脆弱","被当成失控的人"]),
    "projection": ("specific_person", ["有人对自己冷淡","分配不均","被比较"], ["承认自己也有那份情绪","承认自己想靠近"]),
    "reaction_formation": ("specific_person", ["和在意的人独处","对方示弱","被对方拒绝"], ["承认自己恨他","承认自己需要他"]),
    "humor": ("group", ["气氛沉重","有人开始哭","自己被点名"], ["直面事情的严重性","让别人为自己担心"]),
    "sublimation": ("self", ["任务被否定","无事可做","有人质疑他的能力"], ["承认自己撑不住","承认这活没有意义"]),
    "denial": ("self", ["被关心","身体发出信号","有人指出他的状态"], ["承认自己需要帮助","承认情况已经失控"]),
    "splitting": ("specific_person", ["被同一个人既帮助又拒绝","看到喜欢的人做坏事","换班"], ["承认人是复杂的","承认自己也矛盾"]),
    "numbing": ("self", ["回忆过去","目睹他人痛苦","被要求表达"], ["体验情绪本身","被情绪淹没"]),
    "avoidance": ("specific_place", ["接近特定房间","有人提起某件事","遇到特定的人"], ["面对特定的人/地点/记忆","再次受伤"]),
    "distancing": ("self", ["被要求表态","关系变近","被感谢"], ["承认自己在场","承认自己需要别人"]),
    "checking": ("self", ["交接","有人动过他负责的东西","被催"], ["承认事情可能出错","承认自己控制不了"]),
    "somatizing": ("self", ["连续加班","被质疑装病","冲突现场"], ["说出「我撑不住」","承认是情绪问题"]),
    "scanning": ("environment", ["进入陌生空间","人多","背后有人"], ["被突袭","被困住"]),
    "idealization": ("specific_person", ["被理想化对象忽视","有人说那个人不好","那个人犯错"], ["承认那个人也会伤人","承认自己看错了"]),
    "devaluation": ("specific_person", ["失望","被拒绝","对方离开"], ["承认自己曾经需要他","承认自己受伤了"]),
    "omnipotence": ("self", ["任务分配给别人","有人做得比他好","被照顾"], ["承认自己需要别人","承认自己也会失败"]),
    "passive_aggression": ("specific_person", ["被强制指派","觉得不公平","无法拒绝"], ["正面冲突","承认自己在生气"]),
    "identification_aggressor": ("weaker_person", ["获得一点权力","看到比自己弱的人","被上级肯定"], ["承认自己是受害者","承认自己也在伤人"]),
    "acting_out": ("specific_person", ["情绪累积到临界","语言说不出口","被逼问"], ["承认自己在难受","用语言表达"]),
    "turning_against_self": ("self", ["被批评","无法反击","关系断裂"], ["把愤怒指向外面","承认是别人错"]),
    "dissociative_denial": ("self", ["被问到特定事件","回到相似空间","看到相关的人"], ["承认那件事发生过","承认自己在场"]),
    "primitive_idealization": ("specific_person", ["遇到一个特别照顾他的人","被理解的感觉","孤独时"], ["承认那个人也有局限","承认自己可以独立"]),
    "devaluation_of_self": ("self", ["被分配任务","被表扬","被期待"], ["承认自己有能力","接受别人的信任"]),
    "projective_identification": ("specific_person", ["关系变近","被对方看见","感到失控"], ["承认自己的情绪是自己的","不把别人变成敌人"]),
    "projective_identification_weak": ("specific_person", ["对方沉默","关系微妙","不确定对方态度"], ["确认对方真实状态","不假设"]),
    "social_smiling": ("group", ["被问状态","人多的场合","需要表达不满"], ["真实表达","让别人看见自己"]),
    "triangulation": ("specific_person", ["和某人有矛盾","无法直接说","需要支持"], ["直接对话","承担冲突"]),
    "suppression": ("self", ["情绪强烈但场合不对","需要维持功能","被要求忍"], ["现在处理情绪","允许自己崩"]),
}

added = 0
for x in d["defenses"]:
    did = x["id"]
    if did in targets:
        t, trig, prot = targets[did]
        if "target" not in x:
            x["target"] = t
        if "triggers" not in x:
            x["triggers"] = trig
        if "protects" not in x:
            x["protects"] = prot
        added += 1

p.write_text(json.dumps(d, ensure_ascii=False, indent=2), encoding="utf-8")
print(f"enriched {added} defenses")

# 验证
d2 = json.loads(p.read_text(encoding="utf-8"))
missing = 0
for x in d2["defenses"]:
    for k in ["label","definition","observable","protects","target","triggers","cost","when_named","params"]:
        if k not in x:
            missing += 1
print("missing fields:", missing)
