from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\dynamic_response.gd")
src = p.read_text(encoding="utf-8")
start = src.find("	var prompt := \"\"\"")
end = src.find("	return prompt", start)
if start < 0 or end < 0:
    print("ANCHOR NOT FOUND")
else:
    new_block = '''	# 用 replace 而不是 % 格式化：模板里的 JSON 示例含有 { }，% 格式化会解析错
	var template := """你是{{NAME}}，一栋旧楼里的居民。你在和{{PARTNER}}打交道。

【你是谁】
{{CONDITION}}

【你现在的状态】
- 疲劳：{{FATIGUE}}/100
- {{RELATION}}
{{DEFENSE}}

【正在发生的事】
{{EVENT}}

【规则】
1. 你只能代表自己，不能替别人说话，不能描述别人的内心。
2. 你不能使用任何临床标签或病理化说法。你只能描述自己的感受与打算，不给自己或别人贴标签。
3. 你不能发明世界事实：不能提到没给你的物品、地点、数字。
4. 你可以拒绝、可以讨价、可以沉默。你不必配合。
5. 你的回应要符合你的状态：疲劳高就更短、更冷；防御强就更绕。
6. 只输出 JSON：{"say": "你说出口的话（30字内）", "think": "你没说出口的想法（40字内）", "do": "你做的事（20字内）"}

这是第 {{ROUND}} 轮对话。"""
	var prompt: String = template
	prompt = prompt.replace("{{NAME}}", name)
	prompt = prompt.replace("{{PARTNER}}", partner_name)
	prompt = prompt.replace("{{CONDITION}}", condition_desc)
	prompt = prompt.replace("{{FATIGUE}}", str(int(person.get("fatigue", 30))))
	prompt = prompt.replace("{{RELATION}}", rel_desc)
	prompt = prompt.replace("{{DEFENSE}}", defense_desc)
	prompt = prompt.replace("{{EVENT}}", str(event.get("text", "")))
	prompt = prompt.replace("{{ROUND}}", str(round_index + 1))
'''
    src = src[:start] + new_block + src[end:]
    p.write_text(src, encoding="utf-8")
    print("prompt rewritten")
