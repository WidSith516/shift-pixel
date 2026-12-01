from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\cooperation_layer.gd")
src = p.read_text(encoding="utf-8")
old = '''	"identification_aggressor": {
		"effective": ["不给他对更弱者的权力", "指出具体行为", "不强化规矩"],
		"ineffective": ["夸他守规矩", "让他带新人"],
		"why": "给权力会让他重复伤害。指出具体行为才可能打断。",
	},'''
new = '''	"identification_aggressor": {
		"effective": ["不给他对更弱者的权力", "指出具体行为", "不强化规矩"],
		"ineffective": ["夸他守规矩", "让他带新人"],
		"why": "给权力会让他重复伤害。指出具体行为才可能打断。",
	},
	"acting_out": {
		"effective": ["先接住行为", "事后单独问", "给出口"],
		"ineffective": ["当场追责", "要求他解释"],
		"why": "行动化的人说不出原因。先接住，事后他才可能讲。",
	},
	"turning_against_self": {
		"effective": ["把责任放回事情上", "不让他独自承担", "明确说不是他的错"],
		"ineffective": ["跟着说他不好", "让他反省"],
		"why": "他已经把自己当靶子。再推一把会更深。",
	},
	"dissociative_denial": {
		"effective": ["不追问", "换时间再说", "用具体的事把人拉回来"],
		"ineffective": ["要求他回忆", "指出他前后不一"],
		"why": "追问会让他退得更深。用具体的事把他拉回现场。",
	},
	"primitive_idealization": {
		"effective": ["让他看见那个人的局限", "不强化完美形象", "给他别的支点"],
		"ineffective": ["跟着夸那个人", "让他更依赖"],
		"why": "理想化越强，崩塌时越狠。提前给别的支点。",
	},
	"devaluation_of_self": {
		"effective": ["给具体的活", "不接他的自贬", "做完再评价"],
		"ineffective": ["安慰他你很好", "让他先休息"],
		"why": "安慰没用。让他做成一件事，比说一百句有用。",
	},
	"projective_identification": {
		"effective": ["不按他的剧本走", "指出正在发生什么", "离开现场"],
		"ineffective": ["跟他争", "证明自己不是那种人"],
		"why": "争辩会坐实他的预期。不接招才可能断。",
	},
	"projective_identification_weak": {
		"effective": ["直接说没事", "不反复安抚", "给具体的事"],
		"ineffective": ["继续问你怎么了", "反复确认"],
		"why": "反复确认会把没事变成有事。",
	},
	"social_smiling": {
		"effective": ["单独问", "给不用笑的空间", "用书面"],
		"ineffective": ["当众问", "逼他表态"],
		"why": "他的笑是盔甲。没人看的时候才可能放下。",
	},
	"triangulation": {
		"effective": ["要求直接对话", "不当传话人", "把两个人放到一起"],
		"ineffective": ["替他传话", "分别听两边"],
		"why": "传话会让三角更牢。让他们直接说。",
	},
	"suppression": {
		"effective": ["记住这件事", "过一段时间再问", "给他准备好再说"],
		"ineffective": ["逼他现在说", "当没发生"],
		"why": "压抑的人会记账。给时间，但别忘。",
	},'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("10 counters added")
else:
    print("NOT FOUND")
