import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
s = p.read_text(encoding="utf-8")

old = ''' var s:Dictionary=sim.systems_summary()
 if s.is_empty():
  return'''
new = ''' var s:Dictionary=sim.systems_summary()
 if s.is_empty():
  # 第一段还没跑：不显示空字符串，用真实库存先给出「能撑几段」。
  # 这样状态条从开局起就有信息，而不是一片空白。
  var stock:Dictionary=sim.state.get("stock",{})
  var pop:=maxi(1,sim.state.get("residents",[]).size())
  sys_event_label.text="事件 0 件   最严重 0%%"
  sys_social_label.text="说法 0   谣传 0   舆情 0"
  sys_econ_label.text="饭可撑 %d 段   水可撑 %d 段" % [int(stock.get("food",0)/pop),int(stock.get("water",0)/pop)]
  sys_grade_label.text="本段评级 — · 0"
  return'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("strip fallback added")