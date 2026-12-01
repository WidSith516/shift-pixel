import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
lines = p.read_text(encoding="utf-8").splitlines()

def find(pred, start=0):
    for i in range(start, len(lines)):
        if pred(lines[i]):
            return i
    return -1

# ── 1. 顶部改两行 ──
h0 = find(lambda l: "var header=HBoxContainer.new()" in l)
h1 = find(lambda l: 'header.add_child(_button' in l and '_show_menu' in l, h0)
assert h0 > 0 and h1 > h0, (h0, h1)

header_block = ''' var header=VBoxContainer.new();header.add_theme_constant_override("separation",6);root_column.add_child(header)
 var title_row=HBoxContainer.new();title_row.add_theme_constant_override("separation",14);header.add_child(title_row)
 var brand=VBoxContainer.new();title_row.add_child(brand)
 brand.add_child(_label("SHIFT / 交接之后",23,C.accent));brand.add_child(_label("HABITAT 07     路     室内生态 / 0.4",10,C.muted))
 phase_label=_label("",16,C.amber);title_row.add_child(phase_label)
 _space(title_row)
 resource_label=_label("",14,C.text);title_row.add_child(resource_label)
 var action_row=HBoxContainer.new();action_row.add_theme_constant_override("separation",6);header.add_child(action_row)
 action_row.add_child(_button("事件",func():_goto_tab("事件")))
 action_row.add_child(_button("精神",func():_show_psyche()))
 action_row.add_child(_button("协作",func():_show_cooperation()))
 action_row.add_child(_button("外面",func():_show_external()))
 action_row.add_child(_button("采集",func():_show_collection()))
 action_row.add_child(_button("库存",func():_show_inventory()))
 action_row.add_child(_button("排班预览",func():_show_schedule_preview()))
 action_row.add_child(_button("教程",func():guide.restart();_close_modal()))
 action_row.add_child(_button("菜单",_show_menu))
 sys_strip=HBoxContainer.new();sys_strip.add_theme_constant_override("separation",18);root_column.add_child(sys_strip)
 sys_event_label=_label("",12,C.amber);sys_strip.add_child(sys_event_label)
 sys_social_label=_label("",12,C.text);sys_strip.add_child(sys_social_label)
 sys_econ_label=_label("",12,C.accent);sys_strip.add_child(sys_econ_label)
 _space(sys_strip)
 sys_grade_label=_label("",12,C.amber);sys_strip.add_child(sys_grade_label)'''

lines[h0:h1 + 1] = header_block.splitlines()
print("header replaced", h0, h1)

# ── 2. 成员变量 ──
m = find(lambda l: "var main_tabs:TabContainer" in l)
assert m > 0
members = '''var main_tabs:TabContainer
## 世界系统状态条（涌现 / 社交 / 经济）
var sys_strip:HBoxContainer
var sys_event_label:Label
var sys_social_label:Label
var sys_econ_label:Label
var sys_grade_label:Label
## 事件页签
var event_list:ItemList
var event_detail:RichTextLabel
var event_response_box:VBoxContainer
var event_free_input:LineEdit
var event_selected_id:String=""'''
lines[m:m + 1] = members.splitlines()
print("members inserted at", m)

# ── 3. 在 report_box 之前插入事件页构建 ──
r = find(lambda l: 'var report_box=_frame(' in l)
assert r > 0
lines.insert(r, ' _build_events_tab(tabs)')
print("events tab inserted at", r)

# ── 4. 事件页实现，插在 _build_inspector 之前 ──
bi = find(lambda l: l.startswith("func _build_inspector("))
assert bi > 0
impl = '''## ─────────── 第四页：涌现事件 ───────────
## 每段同时有若干件事在发生，玩家只能处理其中一件。
## 不处理的会自己恶化——这是「没有倒计时，但堆积会要命」的落点。
func _build_events_tab(parent:Node) -> void:
 var box=_frame("EVENTS / 本段同时在发生的事",parent)
 box.get_parent().name="事件"
 box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL
 box.get_parent().size_flags_vertical=SIZE_EXPAND_FILL
 box.add_child(_wrap("同一段里几件事一起发生，你只能处理其中一件。处理不了的会自己变严重，并落到具体的人身上。",13,C.muted))
 var split=HBoxContainer.new();split.add_theme_constant_override("separation",10);split.size_flags_vertical=SIZE_EXPAND_FILL;box.add_child(split)
 var left=VBoxContainer.new();left.custom_minimum_size.x=330;left.size_flags_vertical=SIZE_EXPAND_FILL;split.add_child(left)
 event_list=ItemList.new();event_list.size_flags_vertical=SIZE_EXPAND_FILL;event_list.custom_minimum_size=Vector2(320,320)
 event_list.item_selected.connect(_on_event_selected);left.add_child(event_list)
 var right=VBoxContainer.new();right.size_flags_horizontal=SIZE_EXPAND_FILL;right.size_flags_vertical=SIZE_EXPAND_FILL;split.add_child(right)
 event_detail=_rich(Vector2(420,180));event_detail.add_theme_font_size_override("normal_font_size",14);right.add_child(event_detail)
 right.add_child(_label("你的应对（只能选一个）",12,C.accent))
 var scroll=ScrollContainer.new();scroll.custom_minimum_size.y=170;scroll.size_flags_vertical=SIZE_EXPAND_FILL;right.add_child(scroll)
 event_response_box=VBoxContainer.new();event_response_box.size_flags_horizontal=SIZE_EXPAND_FILL;event_response_box.add_theme_constant_override("separation",5);scroll.add_child(event_response_box)
 var free_row=HBoxContainer.new();free_row.add_theme_constant_override("separation",6);right.add_child(free_row)
 event_free_input=LineEdit.new();event_free_input.placeholder_text="或者自己写一句：先别点破，把负荷降下来";event_free_input.size_flags_horizontal=SIZE_EXPAND_FILL;free_row.add_child(event_free_input)
 free_row.add_child(_button("就这样说",_submit_free_event_response))

func _on_event_selected(index:int) -> void:
 var events:Array=sim.pending_events()
 if index<0 or index>=events.size():
  return
 event_selected_id=str((events[index] as Dictionary).get("id",""))
 _refresh_event_detail()

func _refresh_events_tab() -> void:
 if event_list==null:return
 var events:Array=sim.pending_events()
 event_list.clear()
 for e in events:
  var ed:Dictionary=e
  var tag := "%s  ·  严重度 %.0f%%  ·  %d 段未处理" % [str(ed.get("label","")),float(ed.get("severity",0.0))*100.0,int(ed.get("age",0))]
  event_list.add_item(tag)
 if events.is_empty():
  event_list.add_item("本段没有需要处理的事")
  event_selected_id=""
  if event_detail!=null:
   event_detail.text="[color=#7f9390]没有人被逼到那一步。这不等于条件已经安全。[/color]"
  if event_response_box!=null:
   for c in event_response_box.get_children():
    c.queue_free()
  return
 var keep:=-1
 for i in range(events.size()):
  if str((events[i] as Dictionary).get("id",""))==event_selected_id:
   keep=i
   break
 if keep<0:
  keep=0
  event_selected_id=str((events[0] as Dictionary).get("id",""))
 event_list.select(keep)
 _refresh_event_detail()

func _refresh_event_detail() -> void:
 if event_detail==null or event_response_box==null:return
 for c in event_response_box.get_children():
  c.queue_free()
 var events:Array=sim.pending_events()
 var ev:Dictionary={}
 for e in events:
  if str((e as Dictionary).get("id",""))==event_selected_id:
   ev=e
   break
 if ev.is_empty():
  event_detail.text="[color=#7f9390]选一件事，看两边的说法。[/color]"
  return
 var who:=_names_of(str(ev.get("a","")),str(ev.get("b","")))
 event_detail.text="[b]%s[/b]\\n%s\\n[color=#7f9390]张力 %.2f · 主因 %s · %s[/color]\\n" % [
  str(ev.get("label","")),str(ev.get("text","")),float(ev.get("tension",0.0)),
  str(ev.get("dominant","")),who]
 var responses:Array=sim.event_responses(event_selected_id)
 if responses.is_empty():
  event_response_box.add_child(_wrap("这件事没法由你一个人解决。",12,C.muted))
  return
 for r in responses:
  var resp:Dictionary=r
  var b=_button(str(resp.get("label","")),_apply_event_response.bind(str(resp.get("id",""))))
  b.custom_minimum_size.y=32
  b.tooltip_text=str(resp.get("note",""))
  event_response_box.add_child(b)

func _names_of(a:String,b:String) -> String:
 var out:=a
 for p in sim.state.residents:
  if str(p.id)==a:out=str(p.name)
 var outb:=b
 for p in sim.state.residents:
  if str(p.id)==b:outb=str(p.name)
 return "%s / %s" % [out,outb]

func _apply_event_response(response_id:String) -> void:
 if event_selected_id=="":
  return
 var res:Dictionary=sim.respond_event(event_selected_id,response_id)
 if not bool(res.get("ok",false)):
  _notify("没能处理：%s" % str(res.get("error","")))
  return
 if bool(res.get("deferred",false)):
  _notify("你选择先不动。这件事还在这里，而且会继续变严重。")
 else:
  _notify("处理了。另一件事还在原地。")
 event_selected_id=""
 _refresh_all()

func _submit_free_event_response() -> void:
 if event_selected_id=="" or event_free_input==null:
  return
 var text:=event_free_input.text.strip_edges()
 if text.is_empty():
  return
 var res:Dictionary=sim.respond_event_free_text(event_selected_id,text)
 if not bool(res.get("ok",false)):
  _notify("没听懂这句话：%s" % str(res.get("reason",res.get("error",""))))
  return
 event_free_input.text=""
 _notify("你说了自己的话，它被记成一次具体的应对。")
 event_selected_id=""
 _refresh_all()
'''.splitlines()
lines[bi:bi] = impl
print("events impl inserted at", bi)

p.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("done, lines:", len(lines))