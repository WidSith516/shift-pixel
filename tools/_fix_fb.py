from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")
old = '''   var task:=SIM.TASK_ORDER[clampi(index,0,SIM.TASK_ORDER.size()-1)]
   var pos:=Vector2(float(idx_hash(selected_id) % 10), float(idx_hash(selected_id) % 7))
   feedback.play_task(p, task, pos, 3.0, "completed")'''
new = '''   var task: String = SIM.TASK_ORDER[clampi(index,0,SIM.TASK_ORDER.size()-1)]
   var h: int = abs(selected_id.hash())
   var pos := Vector2(float(h % 10), float(h % 7))
   feedback.play_task(p, task, pos, 3.0, "completed")'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("fixed")
else:
    print("NOT FOUND")
