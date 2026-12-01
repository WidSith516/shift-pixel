from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")
old = '''	person_copy.text="[color=#a4c6a8]本人表达[/color]\\n"+str(p.history[0])+"\\n\\n[color=#d9b983]边界[/color]\\n"+str(p.boundary)+"\\n\\n能力："+str(p.skill_note)+"\\n待满足供给记录："+str(p.unmet)+"\\n\\n已知片段\\n"+fragments'''
new = '''	# 技能与目标：可积累、可见进度。精神与行为描述默认不出现（初期只显示出勤与完成）。
	var skill_block = ""
	if p.has("skills_detail"):
		var SK = preload("res://skill_system.gd")
		var rows: Array = SK.profile(p.skills_detail)
		var shown := 0
		for row in rows:
			if shown >= 3:
				break
			var path: Dictionary = SK.growth_path(float(row.proficiency))
			var bar := _mini_bar(float(row.proficiency))
			skill_block += "  %s %s %s  %s\\n" % [_skill_name(str(row.id)), bar,
				str(row.level_name), ("满级" if bool(path.at_max) else "距「%s」还差 %.0f" % [str(path.next_name), float(path.remaining)])]
			shown += 1
	var goal_block = ""
	if p.has("goals"):
		for g in p.goals:
			var mark := "✓" if bool(g.get("done", false)) else "·"
			goal_block += "  %s %s（%.0f/%.0f）\\n" % [mark, str(g.label), float(g.get("progress", 0)), float(g.target)]
	person_copy.text="[color=#a4c6a8]本人表达[/color]\\n"+str(p.history[0])+"\\n\\n[color=#d9b983]边界[/color]\\n"+str(p.boundary)+"\\n\\n[color=#a4c6a8]手上有哪几样活[/color]\\n"+(skill_block if skill_block!="" else "  （还没有记录）")+"\\n[color=#d9b983]他自己想要的[/color]\\n"+(goal_block if goal_block!="" else "  （还没说过）")+"\\n待满足供给记录："+str(p.unmet)+"\\n\\n已知片段\\n"+fragments'''
if old in src:
    src = src.replace(old, new, 1)
    print("person panel patched")
else:
    print("ANCHOR NOT FOUND")

# 追加两个辅助函数
helper = '''
func _skill_name(id:String) -> String:
	var names={"ration":"分饭","water":"看水","maintenance":"修东西","archive":"记本子","care":"照看人","liaison":"跟外面说"}
	return str(names.get(id,id))

func _mini_bar(v:float) -> String:
	var filled=int(round(clampf(v/100.0,0.0,1.0)*8.0))
	return "["+"#".repeat(filled)+"-".repeat(8-filled)+"]"

'''
anchor = "func _select_first_person() -> void:"
if anchor in src:
    src = src.replace(anchor, helper + anchor, 1)
    print("helpers added")
p.write_text(src, encoding="utf-8")
