from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\cooperation_layer.gd")
src = p.read_text(encoding="utf-8")
# 在最后一个防御条目后插入 10 种新的
old = '''	"identification_aggressor": {
		"info_loss": 0.20, "misread": 0.25, "extra_rounds": 1, "conflict": 0.28,
		"block_kind": "用自己被对待的方式对待队友",
		"detail": "他把受过的规矩用在更弱的人身上，队友感到被压。",
	},'''
new = '''	"identification_aggressor": {
		"info_loss": 0.20, "misread": 0.25, "extra_rounds": 1, "conflict": 0.28,
		"block_kind": "用自己被对待的方式对待队友",
		"detail": "他把受过的规矩用在更弱的人身上，队友感到被压。",
	},
	"acting_out": {
		"info_loss": 0.45, "misread": 0.35, "extra_rounds": 0, "conflict": 0.45,
		"block_kind": "不说直接做",
		"detail": "他用行动代替语言，队友只能看到结果，不知道发生了什么。",
	},
	"turning_against_self": {
		"info_loss": 0.35, "misread": 0.20, "extra_rounds": 1, "conflict": 0.10,
		"block_kind": "把错都揽到自己身上",
		"detail": "队友想追责时他已经先自责，问题被情绪盖住。",
	},
	"dissociative_denial": {
		"info_loss": 0.60, "misread": 0.15, "extra_rounds": 2, "conflict": 0.05,
		"block_kind": "问到就空了",
		"detail": "刚才还在讨论的事，一问就说不记得。队友不知道能信哪一句。",
	},
	"primitive_idealization": {
		"info_loss": 0.30, "misread": 0.40, "extra_rounds": 1, "conflict": 0.20,
		"block_kind": "只听某一个人的",
		"detail": "他只信某个人说的，其他队友的话进不去。",
	},
	"devaluation_of_self": {
		"info_loss": 0.25, "misread": 0.20, "extra_rounds": 1, "conflict": 0.08,
		"block_kind": "还没做就说不行",
		"detail": "队友还没安排他就先道歉，安排不下去。",
	},
	"projective_identification": {
		"info_loss": 0.50, "misread": 0.55, "extra_rounds": 2, "conflict": 0.55,
		"block_kind": "把人逼成他怕的样子",
		"detail": "他不断试探，直到队友真的发火，然后说「果然如此」。",
	},
	"projective_identification_weak": {
		"info_loss": 0.35, "misread": 0.35, "extra_rounds": 1, "conflict": 0.25,
		"block_kind": "把没事问成有事",
		"detail": "他假设对方不高兴，反复安抚，对方本来没事被问烦了。",
	},
	"social_smiling": {
		"info_loss": 0.40, "misread": 0.25, "extra_rounds": 0, "conflict": 0.02,
		"block_kind": "一直笑，看不出状态",
		"detail": "他永远点头微笑，队友不知道他真实的想法。",
	},
	"triangulation": {
		"info_loss": 0.35, "misread": 0.40, "extra_rounds": 2, "conflict": 0.30,
		"block_kind": "拉第三个人进来",
		"detail": "两个人有话不直说，都去找第三个人传。",
	},
	"suppression": {
		"info_loss": 0.30, "misread": 0.08, "extra_rounds": 0, "conflict": 0.02,
		"block_kind": "先压着，以后再说",
		"detail": "他说「现在不想这个」，事情被搁置，队友以为过去了。",
	},'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("10 defenses added to COOP_IMPACT")
else:
    print("NOT FOUND")
