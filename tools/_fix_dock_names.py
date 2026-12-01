import pathlib

# 1) data_dock: CURSOR_RAISE 不存在
p = pathlib.Path(r"D:\shift-pixel\prototype\data_dock.gd")
s = p.read_text(encoding="utf-8")
s = s.replace("Control.CURSOR_RAISE", "Control.CURSOR_POINTING_HAND")
p.write_text(s, encoding="utf-8")
print("dock cursor fixed")

# 2) game_shell: _notice -> _notify，systems -> sim.systems_summary/pending
p2 = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace("_notice(", "_notify(")

old = ''' var pending:=0
 if systems!=null and systems.has_method("pending_events"):
  var ev:Array=systems.pending_events()
  pending=ev.size()'''
new = ''' var pending:=0
 # 待处理事件数从系统摘要拿（game_shell 没有 systems 成员，只有 sim 的封装接口）
 var summ:Dictionary=sim.systems_summary()
 pending=int(summ.get("pending",0))'''
assert old in s2, "pending block not found"
s2 = s2.replace(old, new, 1)

p2.write_text(s2, encoding="utf-8")
print("game_shell: notify + pending fixed")