from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\resident_factory.gd")
src = p.read_text(encoding="utf-8")
old = '''		"scanning": "进门先看出口",
	}
	return str(lines.get(d, "自己扛着"))'''
new = '''		"scanning": "进门先看出口",
		"acting_out": "不说直接做",
		"turning_against_self": "把错都揽到自己身上",
		"dissociative_denial": "问到就空了",
		"primitive_idealization": "只听某一个人的",
		"devaluation_of_self": "还没做就说不行",
		"projective_identification": "把人逼成他怕的样子",
		"projective_identification_weak": "把没事问成有事",
		"social_smiling": "一直笑",
		"triangulation": "找第三个人说",
		"suppression": "先压着",
		"idealization": "把人想得太好",
		"devaluation": "把人想得太坏",
		"omnipotence": "什么都自己扛",
		"passive_aggression": "答应但拖着",
		"identification_aggressor": "用受过的规矩压人",
	}
	return str(lines.get(d, "自己扛着"))'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("labels added")
else:
    print("NOT FOUND")
