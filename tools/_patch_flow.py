from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")

# 1) 报告作为第三个 tab
old = ''' notice=_wrap("",12,C.muted);notice.custom_minimum_size.y=20;root_column.add_child(notice)'''
new = ''' # 第三页：报告。一段结束自动切到这一页，不用再开弹窗找报告。
 var report_box=_frame("本段报告",tabs)
 report_box.get_parent().name="报告"
 report_box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL
 report_box.get_parent().size_flags_vertical=SIZE_EXPAND_FILL
 _build_report_tab(report_box)
 notice=_wrap("",12,C.muted);notice.custom_minimum_size.y=20;root_column.add_child(notice)'''
if old in src:
    src = src.replace(old, new, 1)
    print("report tab added")
else:
    print("A NOT FOUND")

# 2) 加 _build_report_tab 与 _main_tabs 引用
fn = '''
## 报告页：内嵌在主界面第三页，不再是弹窗。
func _build_report_tab(parent:Node) -> void:
 var head=HBoxContainer.new();parent.add_child(head)
 head.add_child(_label("同一件事的多种说法",14,C.accent))
 _space(head)
 head.add_child(_button("全部来源",_show_reports))
 var split=HSplitContainer.new();split.size_flags_vertical=SIZE_EXPAND_FILL;split.split_offset=300;parent.add_child(split)
 var left=VBoxContainer.new();left.custom_minimum_size.x=280;split.add_child(left)
 report_list=ItemList.new();report_list.size_flags_vertical=SIZE_EXPAND_FILL;left.add_child(report_list)
 var right=VBoxContainer.new();split.add_child(right)
 report_detail=_rich();report_detail.size_flags_vertical=SIZE_EXPAND_FILL;right.add_child(report_detail)
 report_list.item_selected.connect(func(i):
  var reports:Array=sim.state.get("reports",[])
  if i>=0 and i<reports.size():
   report_detail.text=_report_view(reports[i]))

var report_list:ItemList
var report_detail:RichTextLabel
var main_tabs:TabContainer

## 刷新报告页
func _refresh_report_tab() -> void:
 if report_list==null:return
 report_list.clear()
 var reports:Array=sim.state.get("reports",[])
 for r in reports:
  report_list.add_item(str(r.get("source",""))+"  /  "+str(r.get("speaker_kind","")))
 if report_detail!=null:
  report_detail.text="[color=#7f9390]选一条看两侧说法。[/color]"

func _goto_tab(name:String) -> void:
 if main_tabs==null:return
 for i in range(main_tabs.get_tab_count()):
  if main_tabs.get_tab_title(i)==name:
   main_tabs.current_tab=i
   return

'''
anchor = "func _refresh_all() -> void:"
if anchor in src:
    src = src.replace(anchor, fn + anchor, 1)
    print("report tab functions added")
else:
    print("B NOT FOUND")

# 3) 记录 tabs 引用
old3 = ''' tabs.add_theme_font_size_override("font_size",15);middle.add_child(tabs)'''
new3 = ''' tabs.add_theme_font_size_override("font_size",15);middle.add_child(tabs)
 main_tabs=tabs'''
if old3 in src:
    src = src.replace(old3, new3, 1)
    print("tabs ref saved")
else:
    print("C NOT FOUND")

p.write_text(src, encoding="utf-8")
print("done")
