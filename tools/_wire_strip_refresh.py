import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
lines = p.read_text(encoding="utf-8").splitlines()

def find(pred, start=0):
    for i in range(start, len(lines)):
        if pred(lines[i]):
            return i
    return -1

start = find(lambda l: l.startswith("func _refresh_all("))
assert start > 0
g = find(lambda l: " _refresh_guide()" in l, start)
assert g > start, "guide refresh not found"

block = ''' _refresh_guide()
 _refresh_systems_strip()
 _refresh_events_tab()'''.splitlines()
lines[g:g + 1] = block
print("refresh hooks inserted at", g)

# ── 系统状态条刷新实现：插在 _refresh_all 之后 ──
anchor = find(lambda l: l.startswith("## 排班预览"), g)
assert anchor > 0, "schedule preview anchor not found"

impl = '''## 系统状态条：涌现 / 社交 / 经济三条链路的实时读数。
## 全部取自 sim.systems_summary()，没有占位数字。
func _refresh_systems_strip() -> void:
 if sys_event_label==null:
  return
 var s:Dictionary=sim.systems_summary()
 if s.is_empty():
  return
 var pending:=int(s.get("pending_events",0))
 var sev:=float(s.get("severity_max",0.0))
 sys_event_label.text="事件 %d 件   最严重 %.0f%%" % [pending,sev*100.0]
 sys_social_label.text="说法 %d   谣传 %d   舆情 %d" % [int(s.get("sayings",0)),int(s.get("rumors",0)),int(s.get("opinion",0))]
 sys_econ_label.text="饭可撑 %d 段   水可撑 %d 段" % [int(s.get("runway_food",0)),int(s.get("runway_water",0))]
 sys_grade_label.text="本段评级 %s · %d" % [str(s.get("kpi_grade","—")),int(float(s.get("kpi_score",0.0))*100.0)]

'''.splitlines()
lines[anchor:anchor] = impl
print("sys strip impl inserted at", anchor)

p.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("ok, lines:", len(lines))