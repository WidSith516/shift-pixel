from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")
anchor = "func _skill_name(id:String) -> String:"
addition = '''## 排班预览：把每个人的技能、匹配分、权重拆解显示出来。
## 玩家能看见「为什么是他」，而不是一个黑箱。
func _schedule_preview_text() -> String:
 if sim == null or sim.state.get("residents", []).is_empty():
  return "（还没有名单）"
 var DIR = preload("res://role_director.gd")
 var SK = preload("res://skill_system.gd")
 var dir = DIR.new()
 var capacity := {"ration": 2, "water": 2, "maintenance": 2, "archive": 2, "care": 2, "liaison": 1}
 var sched: Dictionary = dir.schedule(sim.state.residents, capacity, float(sim.state.get("hour", 0.0)))
 var lines: Array = []
 lines.append("[color=#a4c6a8]本段排班预览[/color]")
 lines.append("[color=#7f9390]匹配分 = 技能×0.42 + 目标×0.20 + 疲劳×0.18 + 意愿×0.12 + 重复×0.08[/color]")
 lines.append("")
 for p in sim.state.residents:
  var pid := str(p.id)
  if not sched.has(pid):
   continue
  var entry: Dictionary = sched[pid]
  var task := str(entry.task)
  var d: Dictionary = entry.detail
  var prof := 0.0
  if (p.get("skills_detail", {}) as Dictionary).has(task):
   prof = float(p.skills_detail[task].proficiency)
  var lv: Dictionary = SK.level_of(prof)
  lines.append("[b]%s[/b] → [color=#d9b983]%s[/color]  [color=#7f9390]%.2f[/color]" % [
   str(p.name), _skill_name(task), float(entry.score)])
  lines.append("   %s %s · 熟练 %.0f（%s）" % [_mini_bar(prof), str(lv.name), prof, str(lv.note)])
  lines.append("   [color=#7f9390]技能 %.2f · 目标 %.2f · 疲劳 %.2f · 意愿 %.2f · 重复 %.2f[/color]" % [
   float(d.get("skill",0)), float(d.get("goal",0)), float(d.get("fatigue",0)),
   float(d.get("will",0)), float(d.get("repeat",0))])
  if str(d.get("goal_note", "")) != "":
   lines.append("   [color=#a4c6a8]推进目标：%s[/color]" % str(d.goal_note))
  lines.append("")
 return "\\n".join(lines)

func _show_schedule_preview() -> void:
 _close_modal()
 var col=_modal("排班预览 / 为什么是他")
 var rt=_rich();col.add_child(rt)
 rt.text=_schedule_preview_text()
 rt.custom_minimum_size=Vector2(760,600)
 col.add_child(_button("关闭",_close_modal))

func _skill_name(id:String) -> String:'''
if anchor in src:
    src = src.replace(anchor, addition, 1)
    p.write_text(src, encoding="utf-8")
    print("schedule preview added")
else:
    print("ANCHOR NOT FOUND")
