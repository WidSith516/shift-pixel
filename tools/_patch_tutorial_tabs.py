import pathlib

# ── A. 教程步骤增加"该在哪一页做" ──
p = pathlib.Path(r"D:\shift-pixel\prototype\tutorial_flow.gd")
s = p.read_text(encoding="utf-8")

tabs = {
    "select_person": "场景",
    "assign": "人物",
    "route": "场景",
    "execute": "场景",
    "inspect_event": "场景",
    "inspect_graph": "人物",
    "inspect_report": "报告",
    "next": "报告",
}
for ev, tab in tabs.items():
    marker = f'"event":"{ev}"}}'
    assert marker in s, ev
    s = s.replace(marker, f'"event":"{ev}","tab":"{tab}"}}', 1)

# 增加一个"提示目标控件"的字段，供主界面做高亮
targets = {
    "select_person": "底部人物卡",
    "assign": "右侧任务下拉",
    "route": "调度里的领取窗口",
    "execute": "开始本段",
    "inspect_event": "现场记录",
    "inspect_graph": "分形经验图谱",
    "inspect_report": "本段证词",
    "next": "进入下一段",
}
for ev, target in targets.items():
    marker = f'"event":"{ev}","tab":"{tabs[ev]}"}}'
    assert marker in s, ev
    s = s.replace(marker, f'"event":"{ev}","tab":"{tabs[ev]}","target":"{target}"}}', 1)

# 提供当前步骤的取用接口
s = s.rstrip() + '''

## 当前步骤（越界时返回空字典，调用方不用自己判空）
func current() -> Dictionary:
	if step < 0 or step >= STEPS.size():
		return {}
	return STEPS[step]

## 当前步骤应该在哪个页签做
func current_tab() -> String:
	var c := current()
	return str(c.get("tab", ""))

## 当前步骤要点的控件（给界面做提示用）
func current_target() -> String:
	var c := current()
	return str(c.get("target", ""))

## 进度：已完成的步数 / 总步数
func progress() -> Vector2i:
	return Vector2i(step, STEPS.size())
'''
p.write_text(s, encoding="utf-8")
print("tutorial_flow: tab + target added")