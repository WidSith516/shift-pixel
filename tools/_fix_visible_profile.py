from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\sim.gd")
src = p.read_text(encoding="utf-8")
old = '''	return {"id":p.id,"name":p.name,"role":p.role,"skills":p.skills,"skill_note":p.skill_note,"boundary":p.boundary,"coping":p.coping,"fatigue":p.fatigue,"fatigue_source":"本人自报与工作时段估计；可能不完整","unmet":p.unmet,"last_action":p.last_action,"history":state.profile_notes[p.id].duplicate(),"institution_note":p.institution_note,"history_level":p.history_level}'''
new = '''	return {"id":p.id,"name":p.name,"role":p.role,"skills":p.skills,"skill_note":p.skill_note,
		"boundary":p.boundary,"coping":p.coping,"fatigue":p.fatigue,
		"fatigue_source":"本人自报与工作时段估计；可能不完整","unmet":p.unmet,
		"last_action":p.last_action,"history":state.profile_notes[p.id].duplicate(),
		"institution_note":p.institution_note,"history_level":p.history_level,
		# 技能与目标必须透出，否则界面永远显示「还没有记录」
		"skills_detail":p.get("skills_detail",{}),
		"goals":p.get("goals",[]),
		"primary_skill":p.get("primary_skill","")}'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("visible_profile fixed")
else:
    print("ANCHOR NOT FOUND")
