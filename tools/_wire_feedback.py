from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")

# 1) 成员
if "var feedback" not in src:
    src = src.replace("var voice", "var feedback\nvar voice", 1)
    print("member added")

# 2) _build 里创建播放器
old = ''' _build_timebar(root_column)'''
new = ''' _build_timebar(root_column)
 # 游戏感反馈层：覆盖全屏，不拦截输入
 feedback=preload("res://feedback_player.gd").new()
 add_child(feedback)
 feedback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)'''
if old in src:
    src = src.replace(old, new, 1)
    print("player created")
else:
    print("A NOT FOUND")

# 3) 任务开始时播 feedback
old2 = '''func _change_task(index:int) -> void:'''
if old2 in src:
    fn = '''func _change_task(index:int) -> void:
 # 换任务时播一次反馈：走过去 → 等 → 干
 if feedback != null and sim != null and not selected_id.is_empty():
  var p:Dictionary=sim.resident(selected_id)
  if not p.is_empty():
   var task:=SIM.TASK_ORDER[clampi(index,0,SIM.TASK_ORDER.size()-1)]
   var pos:=Vector2(float(idx_hash(selected_id) % 10), float(idx_hash(selected_id) % 7))
   feedback.play_task(p, task, pos, 3.0, "completed")
'''
    # 只替换函数头，保留原体
    idx = src.find(old2)
    end = src.find("\n", idx)
    orig_head = src[idx:end+1]
    # 原函数下一行开始是原体，我们插在函数头后面
    body_start = end + 1
    src = src[:idx] + fn + src[body_start:]
    print("change_task feedback added")
else:
    print("B NOT FOUND")

p.write_text(src, encoding="utf-8")
print("done")
