import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
lines = p.read_text(encoding="utf-8").splitlines()

def find(pred, start=0):
    for i in range(start, len(lines)):
        if pred(lines[i]):
            return i
    return -1

# ── 1. 成员变量 ──
m = find(lambda l: l.startswith("var guide_frame:PanelContainer"))
if m < 0:
    m = find(lambda l: "var guide_copy:Label" in l)
assert m > 0
lines[m:m + 1] = [
    lines[m],
    'var guide_bar:PanelContainer',
    'var guide_bar_title:Label',
    'var guide_bar_hint:Label',
    'var guide_bar_progress:Label',
    'var _last_guide_step:int=-1',
]

# ── 2. 在 timebar 之前插入全局引导条 ──
t = find(lambda l: l.startswith("func _build_timebar"))
assert t > 0
insert_at = t
block = '''## 全局引导条：常驻在时段条上方，切页签也不会消失。
## 之前引导卡只在「人物」页里，玩家一切到场景页就看不到下一步该做什么——
## 这是"实机引导没做完"最直接的一处。
func _build_guide_bar(parent:Node) -> void:
 guide_bar=PanelContainer.new()
 guide_bar.add_theme_stylebox_override("panel",_style(Color("25332d"),Color("698971"),4))
 parent.add_child(guide_bar)
 var row=HBoxContainer.new();row.add_theme_constant_override("separation",10)
 guide_bar.add_child(row)
 guide_bar_progress=_label("",12,C.accent);guide_bar_progress.custom_minimum_size.x=64;row.add_child(guide_bar_progress)
 var col=VBoxContainer.new();col.add_theme_constant_override("separation",1);col.size_flags_horizontal=SIZE_EXPAND_FILL;row.add_child(col)
 guide_bar_title=_label("",14,C.text);col.add_child(guide_bar_title)
 guide_bar_hint=_wrap("",12,C.muted);col.add_child(guide_bar_hint)
 row.add_child(_button("跳过",func():guide.skip();_refresh_guide()))
 row.add_child(_button("重做",func():guide.restart();_refresh_guide()))

## 把某个已知控件闪一下，指明"点这里"。
## 只对少数关键控件做——满屏闪烁比不闪更糟。
func _pulse_target(target:String) -> void:
 var node:Control=null
 match target:
  "右侧任务下拉":node=task_select
  "开始本段":node=begin_button
  "现场记录":node=event_tape
  "本段证词":node=report_list
  "进入下一段":node=next_button
  "底部人物卡":node=roster.values()[0] if not roster.is_empty() else null
 if node==null or not is_instance_valid(node):
  return
 var tw=create_tween()
 tw.set_loops(2)
 tw.tween_property(node,"modulate",Color(1.45,1.45,1.25),0.18)
 tw.tween_property(node,"modulate",Color.WHITE,0.18)

'''
lines[insert_at:insert_at] = block.splitlines()

# ── 3. 在 _build 里调用（timebar 之前）──
b = find(lambda l: " _build_timebar(root_column)" in l)
assert b > 0
lines.insert(b, " _build_guide_bar(root_column)")

# ── 4. 重写 _refresh_guide：双处更新 + 自动切页 + 高亮 ──
g = find(lambda l: l.startswith("func _refresh_guide"))
assert g > 0
g_end = find(lambda l: l.startswith("func "), g + 1)
assert g_end > g
new_guide = '''func _refresh_guide() -> void:
 var step_int:int=guide.step
 var total:int=GUIDE.STEPS.size()
 # ① 人物页里的详细卡
 if is_instance_valid(guide_title):
  if guide.completed:
   guide_title.text="引导完成 · %d / %d" % [total,total]
   guide_copy.text="你已经走完观察、供给、执行、记录、对照、交接这一整条链。后面没有标准答案。"
  elif not guide.enabled:
   guide_title.text="引导已跳过"
   guide_copy.text="随时点「重做」可以回到第一步。"
  else:
   guide_title.text=str(GUIDE.STEPS[step_int].title)
   guide_copy.text=str(GUIDE.STEPS[step_int].body)
 # ② 全局条
 if is_instance_valid(guide_bar):
  if guide.completed:
   guide_bar_progress.text="%d/%d" % [total,total]
   guide_bar_title.text="引导完成"
   guide_bar_hint.text="接下来怎么处理这段交接，没有标准答案。"
  elif not guide.enabled:
   guide_bar_progress.text="已跳过"
   guide_bar_title.text="引导已跳过"
   guide_bar_hint.text="点「重做」恢复八步引导。"
  else:
   guide_bar_progress.text="%d/%d" % [step_int,total]
   guide_bar_title.text=str(GUIDE.STEPS[step_int].title)
   var tab:=str(GUIDE.STEPS[step_int].get("tab",""))
   var target:=str(GUIDE.STEPS[step_int].get("target",""))
   guide_bar_hint.text=("在【%s】页：%s" % [tab,target]) if tab!="" else str(GUIDE.STEPS[step_int].body)
   # 步骤变了：自动切到该页并提示目标控件
   if step_int!=_last_guide_step and tab!="":
    _last_guide_step=step_int
    _goto_tab(tab)
    call_deferred("_pulse_target",target)
 sim.state.tutorial=guide.payload()

'''
lines[g:g_end] = new_guide.splitlines()

p.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("guide bar added; lines:", len(lines))