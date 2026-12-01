extends Control
# Scene-centred game shell; the old dashboard remains in main.gd as an archived prototype.
const SIM=preload("res://sim.gd")
const ECO=preload("res://ecology_runtime.gd")
const WORLD=preload("res://live_world.gd")
const GRAPH=preload("res://mental_graph.gd")
const THEME=preload("res://ui_theme.gd")
const GUIDE=preload("res://tutorial_flow.gd")
const DOCK=preload("res://data_dock.gd")
const DRAWER=preload("res://resource_drawer.gd")
const SURVIVAL=preload("res://survival_layer.gd")
const VOICESYS=preload("res://voice_system.gd")
const LOCALE=preload("res://locale_service.gd")
const DIALOGUE_TEXT=preload("res://dialogue_text.gd")
const PORTRAIT=preload("res://resident_portrait.gd")
const RESIDENT_WHEEL=preload("res://resident_action_wheel.gd")
## 鍦烘櫙閲岀殑宀椾綅鏍囪 鈫?缁忔祹灞傜殑璁炬柦閿€傛病鏈夋槧灏勭殑鏍囪锛堢敵璇夌偣/闅旂瀹わ級鍙槸宀椾綅锛屼笉鏄鏂姐€?
const STATION_BENCH={"ration":"galley","water":"purifier","maintenance":"workbench","archive":"archive_desk","care":"medpost"}

const GENERATOR=preload("res://room_graph_generator.gd")
const C={"bg":Color("0a1117"),"panel":Color("15222b"),"inner":Color("1c3039"),"line":Color("3b565d"),"text":Color("e1e3d6"),"muted":Color("9bafad"),"accent":Color("a4c6a8"),"amber":Color("d9b983"),"bad":Color("d39b8d")}
var locale=LOCALE.new()
var sim=SIM.new()
var ecology=ECO.new()
var guide=GUIDE.new()
var toast_layer = null
var feedback
var voice
var survival
var world
var _pcg_habitat=null
var board:Dictionary={}
var selected_id=""
var root_column:VBoxContainer
## v0.5.2 楠ㄦ灦鏂板锛氬乏绐勬爮 / 寰呭姙鎶ご / 搴曟爮涓夋€?/ 鏇村鑿滃崟
var presence_rail:VBoxContainer
var presence_expanded:=false
var resident_rows:Dictionary={}
var resident_wheel:Control
var wheel_person_id:=""
var wheel_requested:=false
var todo_badge:Label
var tier_label:Label
var follow_label:Label
var bar_crit:Label
var bar_warn:Label
var bar_ok:Label
var tempo_label:Label
var more_button:MenuButton
var notification_badge:Label
var phase_label:Label
var resource_label:Label
var notice:Label
var person_name:Label
var person_role:Label
var activity:Label
var person_copy:RichTextLabel
var fatigue:ProgressBar
var needs:Label
var task_select:OptionButton
var approach_select:OptionButton
var begin_button:Button
var next_button:Button
var pause_button:Button
var time_slider:HSlider
var time_label:Label
var event_tape:Label
var field_button:Button
var inventory_button:Button
var issue_card_button:Button
var room_selector:OptionButton
var roster:Dictionary={}
var data_dock: Control
var res_drawer: Control
var _dock_rooms: Array = []
var guide_bar:PanelContainer
var guide_bar_title:Label
var guide_bar_hint:Label
var guide_bar_progress:Label
var tutorial_overlay
var _last_guide_step:int=-1
var modal:Control
var modal_content:VBoxContainer
var modal_title=""
var modal_prior_pause=false
var tool_layer:Control
var tool_windows:Array[Control]=[]
var active_tool_window:Control
var tool_window_layout:Dictionary={}
var resident_inspector:Control
var toolbox_cards:Dictionary={}
var toolbox_active:Control
var graph_view
var experience_frame:PanelContainer
var experience_panel
var graph_detail:RichTextLabel
var graph_current:Dictionary={}
var selected_report:Dictionary={}
var selected_event:Dictionary={}
var replaying=false
var refresh_clock=0.0
var surface_clock=0.0
var _last_surface_snapshot: Dictionary = {}
var intro_open=false
var test_mode=false
var current_events:Array=[]
var focus_panel:PanelContainer
var focus_title:Label
var focus_copy:Label
var focus_metrics:Label
var focus_action:Button
var focus_pin:Button
var focus_danger:Label
var _focus_action_id:String=""

var _pending_entry: Dictionary = {}
var tutorial_mode := false
var _tutorial_checkpoint: Dictionary = {}
var _tutorial_checkpoint_note := ""
var _last_tutorial_checkpoint_step := -1
signal tutorial_finish_requested

## 鐢?prototype_bootstrap 鍦ㄥ叆灞€閾惧畬鎴愬悗璋冪敤锛屾妸鍓ф湰/鍚嶅崟/鍧愭爣鐏岃繘鏈祦绋嬨€?
func apply_entry_payload(payload: Dictionary) -> void:
 _pending_entry = payload
 tutorial_mode = str(payload.get("run_kind", "normal")) == "tutorial"
 if is_inside_tree() and sim != null and sim.state.get("residents", []).size() > 0:
  _apply_entry_metadata(payload)

func _apply_entry_metadata(payload: Dictionary) -> void:
  var supplies: Dictionary = payload.get("starting_supplies", {})
  if not supplies.is_empty():
   sim.state.stock = supplies.duplicate(true)
   sim.state.initial_stock = supplies.duplicate(true)
  var entrance: Vector2 = payload.get("entrance", Vector2.ZERO)
  sim.state["entry"] = {
   "position": [entrance.x, entrance.y],
   "floor": int(payload.get("entrance_floor", 1)),
   "scenario_id": str((payload.get("scenario", {}) as Dictionary).get("id", "")),
  }
  sim.state["objectives"] = (payload.get("objectives", []) as Array).duplicate(true)
  sim.state["narrator"] = (payload.get("narrator", {}) as Dictionary).duplicate(true)
  if sim.has_method("set_narrator_profile"):
   sim.set_narrator_profile(sim.state["narrator"])
  var manifest: Dictionary = _pcg_habitat.manifest if _pcg_habitat != null else payload.get("manifest", sim.state.get("manifest", {}))
  sim.state["manifest"] = manifest.duplicate(true)
  if survival != null:
   survival.apply_starting_supplies(manifest, supplies)
  board = sim.default_board()
  if tutorial_mode:board.route="standard"

func _apply_entry(payload: Dictionary) -> void:
  _apply_entry_metadata(payload)
## 鏈鍏ュ眬鐨勯殢鏈虹瀛愶紙鍚屼竴绉掑唴杩炲紑涔熶笉閲嶅锛?
func _fresh_seed() -> int:
 var t := int(Time.get_unix_time_from_system())
 var us := int(Time.get_ticks_usec() % 1000000)
 var extra := int(OS.get_process_id()) * 7919
 return absi((t * 1000003) ^ us ^ extra) % 1000000000 + 1


func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 get_window().title="鑰楃绾?路 EXHAUSTION LINE"
 get_window().min_size=Vector2i(1100,680)
 test_mode=OS.get_cmdline_user_args().has("--smoke-v3")
 guide.configure_mode(tutorial_mode, test_mode)
 _theme()
 # PCG 鑷敱鐢熼暱寤虹瓚鎺ュ叆锛氱瀛愰┍鍔ㄣ€侀獙璇佸櫒淇濊瘉杩為€氾紱澶辫触鍒欎繚鎸佸浐瀹?6 鍖哄厹搴曘€?
 # 蹇呴』鍦?new_game 涔嬪墠娉ㄥ叆鈥斺€斿嚭鐢熺偣鐢?sim 钀借处锛坅ctor_positions锛夛紝鏅氭敞鍏ヤ細
 # 璁╂紨鍛樺仠鍦ㄦ棫鍥哄畾鍥惧潗鏍囦笂锛堣秺鐣屼笉鍙蛋锛宲acked smoke 瀹炴祴锛夈€?
 # 姣忔鍏ュ眬閮界敤鏂扮瀛愶細涔嬪墠杩欓噷鍐欐 177162锛屽鑷翠笉绠℃€庝箞寮€灞€閮芥槸鍚屼竴寮犲浘銆?
 # 鐢ㄧ郴缁熸椂闂?+ 寰鎶栧姩锛岄伩鍏嶅悓涓€绉掑唴杩炲紑涓ゆ鎷垮埌鍚屼竴涓瀛愩€?
 var entry_payload: Dictionary = _pending_entry.duplicate(true)
 var run_seed := int(entry_payload.get("world_seed", _fresh_seed())) if not entry_payload.is_empty() else _fresh_seed()
 var incoming: Array = entry_payload.get("roster", []) if not entry_payload.is_empty() else []
 var habitat=preload("res://pcg_habitat.gd").new()
 var habitat_ok: bool = habitat.setup(run_seed)
 sim._layout_override=habitat if habitat_ok else null
 sim.new_game(run_seed, incoming)
 sim.state["run_kind"] = "tutorial" if tutorial_mode else "normal"
 board=sim.default_board()
 if habitat_ok:
  ecology.attach_layout(habitat)
  _pcg_habitat=habitat
 ecology.setup(sim)
 var run_manifest: Dictionary = habitat.manifest if habitat_ok else GENERATOR.new().generate_versioned(run_seed)
 sim.state["manifest"]=run_manifest.duplicate(true)
 survival=SURVIVAL.new()
 survival.setup(run_seed, run_manifest)
 sim._survival_res=survival
 _apply_room_locks()
 voice=VOICESYS.new()
 voice.setup()
 if not entry_payload.is_empty():
  _apply_entry_metadata(entry_payload)
 else:
  survival.apply_starting_supplies(run_manifest, sim.state.stock)
 ecology.completed.connect(_on_completed)
 ecology.observed.connect(func(e):
  if str(e.get("station", ""))=="survey" or str(e.get("kind", "")) in ["replan","facility_fault","facility_fault_resolved"]:
    _on_event(e)
    if world!=null and str(e.get("kind", "")) in ["facility_fault","facility_fault_resolved"]:
     world.apply_environment_state(sim.state))
 guide.changed.connect(_refresh_guide)
 _build()
 if _pcg_habitat!=null:
  world.attach_habitat(_pcg_habitat)
 await get_tree().process_frame
 world.refresh(sim.state)
 world.bind_ecology(ecology)
 _select_first_person()
 _refresh_all()
 if tutorial_mode:
  _make_tutorial_checkpoint("tutorial_start")
 if OS.get_cmdline_user_args().has("--smoke-dual"):
  await get_tree().process_frame
  var dual_runner=preload("res://runtime_dual_acceptance.gd").new()
  await dual_runner.run(self)
 elif test_mode:
  await get_tree().process_frame
  var runner=preload("res://runtime_acceptance_v3.gd").new()
  await runner.run(self)

func _tr(key:String, fallback:String="") -> String:
 return locale.lookup(key, fallback)

func _on_locale_changed() -> void:
 THEME.set_locale_code(locale.locale)
 theme=THEME.build()
 _build_presence_rail()
 _refresh_room_labels()
 _refresh_localized_controls(self)
 _refresh_all()
 if is_instance_valid(tutorial_overlay):tutorial_overlay.refresh()
 _refresh_console()
 if locale.last_save_error != OK:
  _notify(_tr("ui.settings.save_failed", "语言已切换，但设置未保存。"))
 else:
  _notify(_tr("ui.settings.language_switch", "语言已切换：%s") % locale.locale_label())

func _refresh_localized_controls(node:Node) -> void:
 if node is Button and node.has_meta("locale_key"):
  node.text=locale.lookup(str(node.get_meta("locale_key")))+str(node.get_meta("locale_suffix",""))
 elif node is Label and node.has_meta("locale_key"):
  node.text=locale.lookup(str(node.get_meta("locale_key")))+str(node.get_meta("locale_suffix",""))
 for child in node.get_children():
  _refresh_localized_controls(child)

func _localized_label(key:String,px:int=15,color:Color=C.text) -> Label:
 var label:=_label(locale.lookup(key),px,color)
 label.set_meta("locale_key",key)
 return label

func _room_labels() -> Array:
 var labels:Array=[]
 for key in ["all","rest","ration","water","archive","isolation","common"]:
  labels.append(_tr("ui.scene."+key,key))
 return labels

func _refresh_room_labels() -> void:
 if not is_instance_valid(room_selector):return
 var labels:=_room_labels()
 for i in range(mini(labels.size(),room_selector.item_count)):
  room_selector.set_item_text(i,str(labels[i]))

func _localized_button(key:String,callback:Callable) -> Button:
 var button:=_button(locale.lookup(key),callback)
 button.set_meta("locale_key",key)
 return button

func _switch_locale() -> void:
 locale.toggle_locale()

func _theme() -> void:
 THEME.set_locale_code(locale.locale)
 if not locale.changed.is_connected(_on_locale_changed):
  locale.changed.connect(_on_locale_changed)
 # 缁熶竴璧?UITheme锛氬瓧浣撱€佸瓧鍙枫€佽璺濄€佸唴琛叏閮ㄦ潵鑷?
 # prototype/data/maker_tokens.json锛圡aker dev-kit 鎶借皟锛屽甫 SHA256 鍙鏍革級銆?
 # 鍘熸潵杩欓噷鑷缓 SystemFont 涓婚锛屽拰 ui_theme.gd 鏄袱濂楋紝璋佸悗璁捐皝璧紝
 # 缁撴灉姣忎釜鐣岄潰闀垮緱涓嶄竴鏍凤紝涓枃鍦ㄦ煇浜涙満鍣ㄤ笂杩樹細鎺夋垚鏂瑰潡銆?
 var built: Theme = THEME.build()
 theme = built
func _style(fill:Color,border:Color,radius:int=4) -> StyleBoxFlat:
 var s=StyleBoxFlat.new()
 s.bg_color=fill;s.border_color=border
 s.set_border_width_all(1);s.set_corner_radius_all(radius)
 s.content_margin_left=12;s.content_margin_right=12;s.content_margin_top=9;s.content_margin_bottom=9
 return s

func _label(text:String,px:int=15,color:Color=C.text) -> Label:
 var l=Label.new();l.text=text;l.add_theme_font_size_override("font_size",px);l.add_theme_color_override("font_color",color)
 return l
func _wrap(text:String,px:int=14,color:Color=C.muted) -> Label:
 var l=_label(text,px,color);l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.size_flags_horizontal=SIZE_EXPAND_FILL;return l
func _button(text:String,callback:Callable) -> Button:
 var b=Button.new();b.text=text;b.pressed.connect(callback);b.custom_minimum_size.y=42;return b
func _space(parent:Node) -> void:
 var spacer=Control.new();spacer.size_flags_horizontal=SIZE_EXPAND_FILL;parent.add_child(spacer)
func _frame(title:String,parent:Node) -> VBoxContainer:
 var panel=PanelContainer.new();parent.add_child(panel)
 var box=VBoxContainer.new();box.add_theme_constant_override("separation",THEME.space("sm"));panel.add_child(box)
 if not title.is_empty():box.add_child(_label(title,13,C.accent))
 return box
func _rich(minimum:Vector2=Vector2.ZERO) -> RichTextLabel:
 var r=RichTextLabel.new();r.bbcode_enabled=true;r.scroll_active=true;r.fit_content=false;r.custom_minimum_size=minimum;r.size_flags_horizontal=SIZE_EXPAND_FILL;r.size_flags_vertical=SIZE_EXPAND_FILL;return r
func _option(items:Array,callback:Callable) -> OptionButton:
 var o=OptionButton.new();o.fit_to_longest_item=false;o.size_flags_horizontal=SIZE_EXPAND_FILL;o.custom_minimum_size=Vector2(180,42)
 for text in items:o.add_item(str(text))
 if callback.is_valid():o.item_selected.connect(callback)
 return o

func _build() -> void:
 var background=ColorRect.new();background.color=C.bg;background.set_anchors_and_offsets_preset(PRESET_FULL_RECT);add_child(background)
 var margin=MarginContainer.new();margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,THEME.space("md"))
 add_child(margin)
 root_column=VBoxContainer.new();root_column.add_theme_constant_override("separation",THEME.space("sm"));margin.add_child(root_column)
 tool_layer=Control.new();tool_layer.name="ToolWindowLayer";tool_layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT);tool_layer.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(tool_layer)
 var header=VBoxContainer.new();header.add_theme_constant_override("separation",6);root_column.add_child(header)
 var title_row=HBoxContainer.new();title_row.add_theme_constant_override("separation",12);header.add_child(title_row)
 phase_label=_label("",14,C.amber);title_row.add_child(phase_label)
 title_row.add_child(_label("|",12,C.line))
 resource_label=_label("",13,C.text);resource_label.size_flags_horizontal=SIZE_EXPAND_FILL
 resource_label.clip_text=true;resource_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 title_row.add_child(resource_label)
 notification_badge=_label("● 0",12,C.bad);notification_badge.visible=false;title_row.add_child(notification_badge)
 sys_strip=HBoxContainer.new();sys_strip.add_theme_constant_override("separation",18);root_column.add_child(sys_strip)
 _build_guide_bar(sys_strip)
 guide_bar.visible=tutorial_mode or test_mode
 sys_event_label=_label("",11,C.amber);sys_strip.add_child(sys_event_label)
 sys_social_label=_label("",11,C.text);sys_strip.add_child(sys_social_label)
 sys_econ_label=_label("",11,C.accent);sys_strip.add_child(sys_econ_label)
 _space(sys_strip)
 sys_grade_label=_label("",11,C.amber);sys_strip.add_child(sys_grade_label)
 sys_event_label.hide();sys_social_label.hide();sys_econ_label.hide();sys_grade_label.hide()
 var overview_button:=_button(_tr("ui.ux.overview","鐝姒傚喌"),_show_shift_overview)
 overview_button.custom_minimum_size.y=28;overview_button.add_theme_font_size_override("font_size",11);sys_strip.add_child(overview_button)
 _build_focus_panel(root_column)
 var middle=HBoxContainer.new();middle.add_theme_constant_override("separation",THEME.space("sm"));middle.size_flags_vertical=SIZE_EXPAND_FILL;root_column.add_child(middle)
 # v0.5.2 宸︾獎鏍忥細鍦ㄥ満鐨勪汉銆傞粯璁ゆ敹璧锋垚涓€鏍?30px 绔栨潯锛屽睍寮€鏄?118px銆?
 # 杩欎竴鏍忔槸銆岀涓変釜鍏虫敞鍖恒€嶇殑鍞竴鍊欓€夛紝鎵€浠ュ畠蹇呴』鑳借鏀惰捣鏉ャ€?
 var rail=VBoxContainer.new()
 rail.name="PresenceRail"
 rail.custom_minimum_size.x=30
 rail.size_flags_vertical=SIZE_EXPAND_FILL
 middle.add_child(rail)
 presence_rail=rail
 _build_presence_rail()
 # 鍒嗛〉锛氬満鏅?/ 浜虹墿 / 鎶ュ憡銆備竴灞忓彧鏄剧ず涓€鍖猴紝涓嶅啀鍥涘尯鍚屽睆銆?
 # 宸﹀垪锛氳祫婧愪笌瑙﹀彂鍣紙鐙珛涓€鍒楋紝涓嶅帇鍦ㄥ満鏅笂锛?
 var ui_col=VBoxContainer.new()
 ui_col.name="UIColumn"
 ui_col.custom_minimum_size.x=252
 ui_col.size_flags_vertical=SIZE_EXPAND_FILL
 ui_col.visible=false
 middle.add_child(ui_col)
 var tabs=TabContainer.new();tabs.size_flags_horizontal=SIZE_EXPAND_FILL;tabs.size_flags_vertical=SIZE_EXPAND_FILL
 tabs.tabs_visible=false
 tabs.add_theme_font_size_override("font_size",15);middle.add_child(tabs)
 main_tabs=tabs
 var stage_box=_frame(_tr("ui.scene.title","鍦烘櫙"),tabs);stage_box.get_parent().name="场景";stage_box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL;stage_box.get_parent().size_flags_vertical=SIZE_EXPAND_FILL
 stage_box.get_child(0).set_meta("locale_key","ui.scene.title")
 var room_bar=HFlowContainer.new();room_bar.add_theme_constant_override("h_separation",6);room_bar.add_theme_constant_override("v_separation",4);stage_box.add_child(room_bar)
 room_bar.add_child(_localized_label("ui.scene.public",16,C.accent))
 var rooms=_option(_room_labels(),func(i):world.follow_actor=false;world.focus_zone(i-1))
 room_selector=rooms
 rooms.custom_minimum_size.x=150;rooms.size_flags_horizontal=SIZE_SHRINK_END;room_bar.add_child(rooms)
 room_bar.add_child(_localized_button("ui.scene.overview",func():world.follow_actor=false;world.focus_zone(-1)))
 # 涓婁笅灞傦細鍒嗗眰闅旂涓嬪彧鏈?璧版ゼ姊?鎵嶈兘鎹㈠眰锛岃繖涓寜閽氨鏄氦浜掑叆鍙?
 room_bar.add_child(_localized_button("ui.scene.floor",func():_toggle_floor()))
 # v0.5.2 甯搁┗涓夊姩璇嶏細瑙傚療 / 浜よ皥 / 绉诲姩銆傚鐗╀氦浜掗潬鐐瑰疄浣擄紝涓嶅崰甯搁┗浣嶃€?
 room_bar.add_child(_label("|",11,C.line))
 room_bar.add_child(_localized_button("ui.scene.observe",_observe_now))
 room_bar.add_child(_localized_button("ui.scene.talk",_open_talk))
 room_bar.add_child(_localized_button("ui.scene.follow",_move_to_selected))
 world=WORLD.new();world.size_flags_horizontal=SIZE_EXPAND_FILL;world.size_flags_vertical=SIZE_EXPAND_FILL;world.custom_minimum_size=Vector2(640,300);stage_box.add_child(world)
 # 璧勬簮鎶藉眽鎸傚湪宸﹀垪椤堕儴
 res_drawer=DRAWER.new()
 res_drawer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 res_drawer.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
 ui_col.add_child(res_drawer)
 res_drawer.advance_segment.connect(_next_segment)
 resident_wheel=RESIDENT_WHEEL.new();world.add_child(resident_wheel);world.action_wheel=resident_wheel;resident_wheel.hide()
 resident_wheel.action_requested.connect(_resident_wheel_action)
 resident_wheel.task_requested.connect(_resident_wheel_task)
 resident_wheel.submenu_opened.connect(func():if is_instance_valid(tutorial_overlay):tutorial_overlay.refresh())
 resident_wheel.target_changed.connect(func():if is_instance_valid(tutorial_overlay):tutorial_overlay.refresh())
 resident_wheel.closed.connect(func():wheel_requested=false;resident_wheel.set_submenu(false);resident_wheel.hide())
 world.actor_selected.connect(func(id):_select_person(id);_open_resident_wheel(id))
 world.station_selected.connect(_choose_station)
 world.station_activated.connect(_open_bench_for_marker)
 field_button=_button("琛ョ粰鎼滄煡",_show_collection)
 field_button.name="FieldSearch"
 field_button.tooltip_text="Replace one resident's shift assignment with a public supply search and delivery."
 room_bar.add_child(field_button)
 # Resident suggestions are available in the selected resident's inspector.
 var tape=HBoxContainer.new();tape.add_theme_constant_override("separation",10);stage_box.add_child(tape)
 # v0.5.2 寰呭姙鎶ご锛氱孩鐐规€绘暟鍏ㄥ睆鍙湪杩欓噷鍑虹幇涓€娆★紱涓夌骇涓ラ噸搴?+ 璺熼殢鐘舵€?+ 澶勭疆鍏ュ彛閮藉湪杩欎竴琛屻€?
 todo_badge=_label("* 0 pending",13,C.bad);todo_badge.custom_minimum_size.x=102;tape.add_child(todo_badge)
 event_tape=_wrap("居民在室内自主活动。规划期间不扣资源，也不产生岗位产出。",12,C.text);event_tape.visible=false;tape.add_child(event_tape)
 tier_label=_label("鑷村懡 0 路 绱ф€?0 路 鑳屾櫙 0",11,C.muted);tier_label.visible=false;tape.add_child(tier_label)
 follow_label=_label("● 跟随 你",11,C.amber);follow_label.visible=false;tape.add_child(follow_label)
 var situation_cards=HBoxContainer.new();situation_cards.name="SituationCards";situation_cards.add_theme_constant_override("separation",THEME.space("xs"));tape.add_child(situation_cards)
 var resource_card:=_localized_button("ui.value_desk.resource_card",_show_inventory_preview)
 resource_card.set_meta("tutorial_id","物资入口")
 situation_cards.add_child(resource_card)
 issue_card_button=_button("",_show_event_tool);situation_cards.add_child(issue_card_button)
 situation_cards.add_child(_localized_button("ui.value_desk.goal_card",_show_goal_tool))
 var cards=HBoxContainer.new();cards.add_theme_constant_override("separation",THEME.space("xs"));cards.visible=false;stage_box.add_child(cards)
 for p in sim.state.residents:
  var card=_button(p.name,func():_select_person(p.id));card.size_flags_horizontal=SIZE_EXPAND_FILL;card.custom_minimum_size=Vector2(82,44);card.add_theme_font_size_override("font_size",12)
  # v0.5.2锛氬悕瀛楀繀椤昏兘瑁併€? 寮犲崱鎸夋枃瀛楀搴︽拺寮€浼氭妸鏁撮〉椤跺嚭绐楀彛鍙充晶銆?
  card.clip_text=true
  card.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  cards.add_child(card);roster[p.id]=card
 # v0.5.2锛氳繖琛屾彁绀哄崰 18px 楂樺害鍗村彧鍦ㄧ涓€娆℃湁鐢紝鍒犳帀锛涗笘鐣岃鍥鹃渶瑕佽繖 18px銆?
 _build_inspector(tabs)
 _build_timebar(root_column)
 # 娓告垙鎰熷弽棣堝眰锛氳鐩栧叏灞忥紝涓嶆嫤鎴緭鍏?
 feedback=preload("res://feedback_player.gd").new()
 add_child(feedback)
 feedback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var toast_script=load("res://toast.gd")
 if toast_script!=null:
  toast_layer=toast_script.new()
  add_child(toast_layer)
 # 绗笁椤碉細鎶ュ憡銆備竴娈电粨鏉熻嚜鍔ㄥ垏鍒拌繖涓€椤碉紝涓嶇敤鍐嶅紑寮圭獥鎵炬姤鍛娿€?
 _build_events_tab(tabs)
 _build_data_dock(middle)
 # v0.5.2锛氬彸鏍忥紙鎸囨爣 / 居民 / 鎴块棿锛夐粯璁ゆ敹璧枫€傚畠鏄搴?520 + 楂樺害 773 鐨勪富瑕佹潵婧愶紝
 # 涓€鏀惰捣锛宮iddle_min 灏变粠 1616脳1038 鎺夊洖绐楀彛浠ュ唴銆傝鐪嬬殑鏃跺€欎粠銆屸嫰 鏇村銆嶉噷寮€銆?
 if data_dock != null:
  data_dock.visible=false
 _build_psyche_side()
 _build_tutorial_overlay()
 var report_box=_frame("鏈鎶ュ憡",tabs)
 report_box.get_parent().name="报告"
 report_box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL
 report_box.get_parent().size_flags_vertical=SIZE_EXPAND_FILL
 _build_report_tab(report_box)
 notice=_wrap("",12,C.muted);notice.custom_minimum_size.y=8;root_column.add_child(notice)

## 鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€ v0.5.2 楠ㄦ灦锛? 鍏ュ彛 / 宸︾獎鏍?/ 寰呭姙鎶ご / 搴曟爮涓夋€?鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€
func _nav_button(text:String,cb:Callable) -> Button:
 var b=_button(text,cb)
 b.custom_minimum_size.x=62
 b.add_theme_font_size_override("font_size",13)
 return b


func _on_more_pressed(id:int) -> void:
 match id:
  0:_show_psyche()
  1:_show_cooperation()
  2:_show_external()
  3:_show_collection()
  4:_show_schedule_preview()
  5:guide.restart();_close_modal()
  6:_show_menu()
  7:_toggle_dock()
  8:_show_room_access()


## 鍙虫爮寮€鍏筹細榛樿鏀惰捣锛屽洜涓哄畠鐨勬渶灏忓昂瀵告湰韬氨鏄孩鍑虹殑涓诲洜銆?
func _toggle_dock() -> void:
 if data_dock == null:return
 data_dock.visible=not data_dock.visible


## 宸︿晶绐勬爮锛氬€肩彮鍙?/ 居民 / 宸ュ叿绠便€傚眳姘戝悕鍗曚笉鍐嶆尋鍗犱富鍦烘櫙锛岀偣鍑诲悗鎵撳紑鍙充晶妫€鏌ュ櫒銆?
func _build_presence_rail() -> void:
  if not is_instance_valid(presence_rail):return
  for c in presence_rail.get_children():
   presence_rail.remove_child(c)
   c.queue_free()
  presence_rail.custom_minimum_size.x=128
  presence_rail.add_child(_label(_tr("ui.nav.section", "瀵艰埅"),11,C.muted))
  var duty:=_button(_tr("ui.nav.value_desk", "值班台"),_go_duty_tab)
  duty.tooltip_text=_tr("ui.nav.duty_hint", "回到主场景 / 当前段执行");presence_rail.add_child(duty)
  var residents:=_button(_tr("ui.nav.residents", "居民"),_show_resident_inspector)
  residents.tooltip_text=_tr("ui.nav.residents_hint", "鎵撳紑鍙充晶居民妫€鏌ュ櫒");presence_rail.add_child(residents)
  var tools:=_button(_tr("ui.nav.toolbox", "工具箱"),_show_toolbox_window)
  tools.tooltip_text=_tr("ui.nav.toolbox_hint", "事件、记录、设施和管理工具");tools.set_meta("tutorial_id","工具箱");presence_rail.add_child(tools)
  if tutorial_mode:
   var direct_dispatch:=_button(_tr("ui.resident.open_dispatch", "打开调度"),_show_dispatch)
   direct_dispatch.set_meta("tutorial_id","打开调度")
   presence_rail.add_child(direct_dispatch)
  presence_rail.add_child(_label("",10,C.line))
  var count:=_label(_tr("ui.nav.present", "鍦ㄥ満 %d") % sim.state.residents.size(),11,C.amber)
  count.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;presence_rail.add_child(count)
  var resident_scroll:=ScrollContainer.new()
  resident_scroll.custom_minimum_size.y=100
  resident_scroll.size_flags_vertical=SIZE_EXPAND_FILL
  resident_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
  presence_rail.add_child(resident_scroll)
  var resident_list:=VBoxContainer.new()
  resident_list.size_flags_horizontal=SIZE_EXPAND_FILL
  resident_scroll.add_child(resident_list)
  resident_rows.clear()
  for p in sim.state.residents:
   var pid:=str(p.get("id",""))
   var nm:=str(p.get("name","?"))
   var b:=_button("",func():_focus_resident_from_roster(pid))
   b.custom_minimum_size.y=58;b.tooltip_text=nm
   b.set_meta("tutorial_id","居民名单")
   var row:=HBoxContainer.new();row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);row.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(row)
   var portrait=PORTRAIT.new();portrait.custom_minimum_size=Vector2(36,48);portrait.set_person(p);row.add_child(portrait)
   var textcol:=VBoxContainer.new();textcol.size_flags_horizontal=SIZE_EXPAND_FILL;textcol.mouse_filter=Control.MOUSE_FILTER_IGNORE;row.add_child(textcol)
   var name_label:=_label(nm,12,C.text);name_label.clip_text=true;name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;textcol.add_child(name_label)
   var action_label:=_label("",10,C.muted);action_label.clip_text=true;action_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;textcol.add_child(action_label)
   resident_list.add_child(b)
   resident_rows[pid]={"button":b,"portrait":portrait,"action":action_label}


func _tool_window(id:String,title:String,initial_pos:Vector2,initial_size:Vector2,builder:Callable) -> Control:
 if tutorial_mode:
  var allowed := false
  match id:
   "resident_inspector": allowed = _tutorial_step_event() in ["inspect_person", "assign", "ack_open_plan"]
   "inventory_tool": allowed = _tutorial_step_event() == "resources"
   "toolbox": allowed = _tutorial_step_event() in ["open_toolbox", "inspect_facilities"]
   "management_tool": allowed = _tutorial_step_event() == "inspect_facilities"
   "events_tool": allowed = _tutorial_step_event() == "inspect_event"
   "reports_tool": allowed = _tutorial_step_event() in ["review_feedback", "inspect_report"]
  if not allowed:
   _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))
   return null
 for existing in tool_windows:
  if is_instance_valid(existing) and str(existing.get_meta("tool_id",""))==id:
   _focus_tool_window(existing)
   return existing
 if tool_windows.size()>=3:
  _notify("工具窗已达到3个；请先关闭或收纳一个窗口。")
  return null
 var frame=preload("res://tool_window_frame.gd").new()
 frame.set_meta("tool_id",id)
 var saved:Dictionary=tool_window_layout.get(id,{})
 var pos:Vector2=saved.get("position",initial_pos)
 var size:Vector2=saved.get("size",initial_size)
 var content:VBoxContainer=frame.setup(id,title,pos,size)
 var title_keys={"toolbox":"ui.window.toolbox","events_tool":"ui.window.events","reports_tool":"ui.window.reports","management_tool":"ui.window.management","inventory_tool":"ui.window.supply_pressure","resident_inspector":"ui.window.resident_inspector","goal_tool":"ui.goal.title"}
 if title_keys.has(id):
  var title_key:String=str(title_keys[id])
  frame.title_label.set_meta("locale_key",title_key)
  frame.title_label.set_meta("locale_suffix",title.trim_prefix(locale.lookup(title_key)))
 tool_layer.add_child(frame)
 frame.position=frame._clamp_position(frame.position)
 tool_windows.append(frame)
 frame.close_requested.connect(_close_tool_window)
 frame.focus_requested.connect(_focus_tool_window)
 if builder.is_valid():builder.call(content)
 _focus_tool_window(frame)
 if is_instance_valid(tutorial_overlay):tutorial_overlay.refresh()
 return frame

func _focus_tool_window(frame:Control) -> void:
  if frame==null or not is_instance_valid(frame):return
  active_tool_window=frame
  var idx:=tool_windows.find(frame)
  if idx>=0:
   tool_windows.remove_at(idx)
   tool_windows.append(frame)
  if is_instance_valid(tool_layer):tool_layer.move_child(frame,tool_layer.get_child_count()-1)
  for window in tool_windows:
   if is_instance_valid(window):window.modulate=Color("fff7df") if window==frame else Color.WHITE

func _close_tool_window(frame:Control) -> void:
  if frame==null or not is_instance_valid(frame):return
  var id:=str(frame.get_meta("tool_id",""))
  tool_window_layout[id]={"position":frame.position,"size":frame.size}
  tool_windows.erase(frame)
  if active_tool_window==frame:active_tool_window=tool_windows[-1] if not tool_windows.is_empty() else null
  frame.queue_free()

func _close_top_tool_window() -> void:
  if tool_windows.is_empty():return
  _close_tool_window(tool_windows[-1])

func _show_resident_inspector() -> void:
  guide.accept("inspect_person")
  if selected_id.is_empty():_select_first_person()
  var pid:=str(selected_id)
  for existing in tool_windows.duplicate():
   if is_instance_valid(existing) and str(existing.get_meta("tool_id",""))=="resident_inspector":
    if str(existing.get_meta("resident_id",""))==pid:
     _focus_tool_window(existing)
     return
    _close_tool_window(existing)
  var inspector_height:=minf(570.0,maxf(300.0,get_viewport_rect().size.y-250.0))
  var inspector:Control=_tool_window("resident_inspector",_tr("ui.window.resident_inspector", "居民妫€鏌ュ櫒")+" 路 "+_name_of(pid),Vector2(1370,118),Vector2(360,inspector_height),func(col):_build_resident_inspector(col,pid))
  if is_instance_valid(inspector):
   inspector.set_meta("resident_id",pid)
   inspector.set_meta("tutorial_id","居民检查器")

func _build_resident_inspector(col:VBoxContainer,pid:String) -> void:
  var p:Dictionary=sim.visible_profile(pid)
  var identity:=HBoxContainer.new();identity.add_theme_constant_override("separation",10);col.add_child(identity)
  var portrait=PORTRAIT.new();portrait.custom_minimum_size=Vector2(54,72);portrait.set_person(sim.resident(pid));identity.add_child(portrait)
  var identity_text:=VBoxContainer.new();identity_text.size_flags_horizontal=SIZE_EXPAND_FILL;identity.add_child(identity_text)
  identity_text.add_child(_wrap(str(p.get("name","居民")),16,C.accent))
  var current_action:=str((ecology.actors.get(pid,{}) as Dictionary).get("label",p.get("last_action","")))
  identity_text.add_child(_wrap(current_action,13,C.text))
  var task_id:=str(board.get("assignments",{}).get(pid,{}).get("task","rest"))
  var task_label:=_tr("ui.task."+task_id,str(SIM.TASKS.get(task_id,{}).get("label",task_id)))
  col.add_child(_wrap("%s %d / 100 · %s %d\n%s：%s" % [_tr("ui.resident.fatigue", "疲劳估计"),int(p.get("fatigue",0)),_tr("ui.resident.unmet", "未满足供给"),int(p.get("unmet",0)),_tr("ui.resident.assignment", "安排"),task_label],13,C.text))
  var task_names:Array=[]
  for key in SIM.TASK_ORDER:
   task_names.append(_tr("ui.task."+str(key),str(SIM.TASKS[key].get("lived",key))))
  var task:=_option(task_names,func(index):
   if ecology.running or sim.state.phase!="planning" or not board.get("assignments",{}).has(pid):return
   _select_person(pid,false)
   _change_task(index))
  task.set_meta("tutorial_id","主要安排")
  task.select(maxi(0,SIM.TASK_ORDER.find(str(board.get("assignments",{}).get(pid,{}).get("task","rest")))))
  task.disabled=ecology.running or sim.state.phase!="planning"
  col.add_child(task)
  col.add_child(_localized_button("ui.resident.open_graph",func():_select_person(pid,false);_show_graph()))
  var dispatch_button:=_localized_button("ui.resident.open_dispatch",_show_dispatch)
  dispatch_button.set_meta("tutorial_id","打开调度");col.add_child(dispatch_button)
  col.add_child(_localized_button("ui.resident.open_talk",func():_select_person(pid,false);_open_talk()))
  col.add_child(_localized_button("ui.scene.suggestion",func():_select_person(pid,false);_request_native_decision()))

func _go_duty_tab() -> void:
 if tutorial_mode and guide.current_tab()!="鍦烘櫙":
  _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))
  return
 _goto_tab("场景")

func _show_shift_overview() -> void:
 _refresh_systems_strip()
 var col=_modal(_tr("ui.ux.overview","鐝姒傚喌"))
 for line in [resource_label.tooltip_text,sys_event_label.text,sys_social_label.text,sys_econ_label.text,sys_grade_label.text]:
  if not str(line).is_empty():col.add_child(_wrap(str(line),15,C.text))

func _focus_resident_from_roster(pid:String) -> void:
 if not is_instance_valid(world) or not ecology.actors.has(pid):return
 var floor_index:int=world._actor_floor(pid)
 if floor_index>0 and world.preview_floor!=floor_index:world.set_preview_floor(floor_index)
 _goto_tab("场景")
 _select_person(pid)
 world.follow_actor=false
 world.focus_person(pid)
 _open_resident_wheel(pid)

func _open_resident_wheel(pid:String) -> void:
 if not is_instance_valid(resident_wheel) or not ecology.actors.has(pid):return
 wheel_person_id=pid
 wheel_requested=true
 _update_resident_wheel()
 if is_instance_valid(tutorial_overlay):tutorial_overlay.refresh()

func _update_resident_wheel() -> void:
 if not is_instance_valid(resident_wheel) or not is_instance_valid(world):return
 if not wheel_requested or wheel_person_id!=selected_id or modal!=null or replaying:
  resident_wheel.hide();return
 var point:Dictionary=world.actor_screen_point(wheel_person_id)
 if point.is_empty():resident_wheel.hide();return
 var center:Vector2=point.position
 var bounds:Vector2=world.size
 if not resident_wheel.dragging:resident_wheel.set_wheel_anchor(center,bounds)
 var planning:bool=not ecology.running and str(sim.state.phase)=="planning" and not sim.state.finished
 var room:=_actor_room_id(wheel_person_id)
 var can_talk:bool=planning and room in ["interview_a","interview_b"] and sim.hours_left(wheel_person_id,4)>=1
 if can_talk and _pcg_habitat!=null and ecology.actors.has(wheel_person_id):
  var room_data:Dictionary=_pcg_habitat.room_at(ecology.actors[wheel_person_id].get("position",Vector2.ZERO))
  var room_id:=str(room_data.get("id",""))
  if room_id!="" and _pcg_habitat.is_room_locked(room_id):can_talk=false
 var task_labels:Dictionary={}
 for task_id in SIM.TASK_ORDER:
  task_labels[task_id]=_tr("ui.task."+str(task_id),str(SIM.TASKS[task_id].get("lived",task_id)))
 var available_tasks:Array=sim.available_assignment_tasks(wheel_person_id,board) if planning else []
 resident_wheel.configure_tasks(available_tasks,task_labels)
 resident_wheel.configure({"focus":_tr("ui.ux.follow","跟随"),"assign":_tr("ui.ux.assign","安排"),"record":_tr("ui.ux.record","居民记录"),"talk":_tr("ui.ux.talk","正式访谈")},{"focus":true,"assign":planning and not available_tasks.is_empty(),"record":true,"talk":can_talk},{"assign":_tr("ui.ux.planning_only","当前没有可提出的安排"),"talk":_tr("ui.ux.talk_unavailable","需规划阶段、已到访谈室、门禁开放且有剩余工时")})
 resident_wheel.show()

func _resident_wheel_action(action:String) -> void:
 if wheel_person_id!=selected_id:return
 match action:
  "focus":_move_to_selected()
  "assign":
   if ecology.running or sim.state.phase!="planning":return
   _show_resident_inspector()
  "record":_show_resident_inspector()
  "talk":_open_talk()
 wheel_requested=false
 if is_instance_valid(resident_wheel):resident_wheel.set_submenu(false);resident_wheel.hide()
 if is_instance_valid(tutorial_overlay):tutorial_overlay.refresh()

func _resident_wheel_task(task_id:String) -> void:
 if wheel_person_id!=selected_id or ecology.running or sim.state.phase!="planning":return
 if not sim.available_assignment_tasks(wheel_person_id,board).has(task_id):return
 var task_index:=SIM.TASK_ORDER.find(task_id)
 if task_index<0:return
 _change_task(task_index)
 wheel_requested=false
 if is_instance_valid(resident_wheel):resident_wheel.set_submenu(false);resident_wheel.hide()
 if is_instance_valid(tutorial_overlay):tutorial_overlay.refresh()

func _find_tool_window(id:String) -> Control:
 for window in tool_windows:
  if is_instance_valid(window) and str(window.get_meta("tool_id",""))==id:
   return window
 return null

func _show_toolbox_window() -> void:
  if tutorial_mode and is_instance_valid(_find_tool_window("toolbox")):
   guide.accept("open_toolbox")
   return
  if not _tutorial_action_allowed(["open_toolbox", "inspect_facilities"]):return
  var toolbox:=_tool_window("toolbox",_tr("ui.window.toolbox", "工具箱 · 事务 / 记录 / 管理"),Vector2(190,118),Vector2(450,500),_build_toolbox)
  if tutorial_mode and is_instance_valid(toolbox):
   guide.accept("open_toolbox")

func _build_toolbox(col:VBoxContainer) -> void:
  col.add_child(_wrap(_tr("ui.window.non_modal_hint", "鍦烘櫙缁х画杩愯"),13,C.muted))
  col.add_child(_localized_label("ui.toolbox.section.issue",14,C.accent))
  col.add_child(_localized_button("ui.toolbox.issue",func():_show_event_tool()))
  var facilities_button:=_localized_button("ui.toolbox.facilities",_show_management_tool)
  facilities_button.set_meta("tutorial_id","管理工具")
  col.add_child(facilities_button)
  col.add_child(_localized_button("ui.toolbox.collection",func():_show_collection()))
  col.add_child(_localized_label("ui.toolbox.section.record",14,C.accent))
  col.add_child(_localized_button("ui.toolbox.report",func():_show_report_tool()))
  col.add_child(_localized_button("ui.toolbox.graph",_show_graph))
  col.add_child(_localized_label("ui.toolbox.section.manage",14,C.accent))
  col.add_child(_localized_button("ui.toolbox.schedule",func():_show_schedule_preview()))
  col.add_child(_localized_button("ui.toolbox.menu",func():_show_menu()))

func _show_goal_tool() -> void:
 _tool_window("goal_tool",_tr("ui.goal.title","褰撶彮鐩爣"),Vector2(430,130),Vector2(400,360),_build_goal_tool)

func _objective_label(objective:Dictionary)->String: return _tr("scenario.%s.objective.%s.label" % [str(sim.state.get("entry",{}).get("scenario_id","")),str(objective.get("id",""))],str(objective.get("label",objective.get("detail",""))))

func _build_goal_tool(col:VBoxContainer) -> void:
 var objectives:Array=sim.state.get("objectives",[])
 var shown:=0
 for raw in objectives:
  var objective:Dictionary=raw
  if not bool(objective.get("visible",true)):continue
  var label:=_wrap(_objective_label(objective),15,C.text)
  col.add_child(label)
  shown+=1
 if shown==0:
  col.add_child(_localized_label("ui.goal.empty",13,C.muted))
 var focus:Dictionary=sim.focus_view()
 if not focus.is_empty():
  col.add_child(_wrap(str(focus.get("reason","")),13,C.muted))
  col.add_child(_localized_button("ui.focus.open",_follow_focus))

func _show_inventory_preview() -> void:
 if not _tutorial_action_allowed(["resources"]):return
 _tool_window("inventory_tool",_tr("ui.window.supply_pressure", "资源压力 · 预计消耗"),Vector2(170,120),Vector2(430,360),_build_inventory_tool)

func _build_inventory_tool(col:VBoxContainer) -> void:
 var brief:Dictionary=sim.resource_brief()
 var registered:Dictionary=sim.player_registered_stock()
 var actual:Dictionary=survival.stocks_actual() if survival!=null else {}
 col.add_child(_wrap(_tr("ui.inventory.preview_note","资源卡只做预读，不替代物资账。结算仍以实际库存和生存规则为准。"),12,C.muted))
 col.add_child(_wrap(_tr("tutorial.campaign.resource_compare", "登记 饭%d / 水%d · 可用 饭%d / 水%d\n预计安全线 饭%d 段 / 水%d 段") % [int(registered.get("food",0)),int(registered.get("water",0)),int(actual.get("food",actual.get("processed_food",0))),int(actual.get("water",0)),int(brief.get("food_runway",0)),int(brief.get("water_runway",0))],15,C.text))
 col.add_child(_wrap(_tr("ui.inventory.forecast","本段最低需求：饭%d · 水%d\n结算后余量：饭%+d · 水%+d\n预计安全线：饭%d段 · 水%d段\n状态：%s") % [int(brief.get("food_need",0)),int(brief.get("water_need",0)),int(brief.get("food_after_need",0)),int(brief.get("water_after_need",0)),int(brief.get("food_runway",0)),int(brief.get("water_runway",0)),str(brief.get("forecast_band","瀹夊叏"))],15,C.text))
 var full:=_localized_button("ui.inventory.open_full",_show_inventory)
 full.set_meta("tutorial_id","打开完整物资账")
 col.add_child(full)

func _show_event_tool() -> void:
  _tool_window("events_tool",_tr("ui.window.events", "事务 · 待处理事件"),Vector2(650,145),Vector2(560,520),_build_event_tool)

func _build_event_tool(col:VBoxContainer) -> void:
 var list:=ItemList.new();list.custom_minimum_size.y=110;col.add_child(list)
 var detail:=_rich(Vector2(0,100));col.add_child(detail)
 var responses:=VBoxContainer.new();col.add_child(responses)
 var events:Array=sim.pending_events().duplicate(true)
 if events.is_empty():
  detail.text=_tr("ui.issue.empty", "当前没有待处理事件。")
  guide.accept("inspect_event")
  return
 for e in events:
  list.add_item("%s 路 %.0f%%" % [str(e.get("label","浜嬩欢")),float(e.get("severity",0))*100.0])
 list.item_selected.connect(func(i):
  if i<0 or i>=events.size():return
  var event:Dictionary=events[i]
  guide.accept("inspect_event")
  var id:=str(event.get("id",""))
  detail.text="[b]%s[/b]\n%s\n\n%s" % [str(event.get("label","")),str(event.get("situation",event.get("text",""))),str(event.get("limit",""))]
  for child in responses.get_children():
   responses.remove_child(child)
   child.queue_free()
  for option in sim.event_responses(id):
   var action:Dictionary=option
   var button=_button(_response_text(action,"label",str(action.get("label",""))),func():
    var result:Dictionary=sim.respond_event(id,str(action.get("id","")))
    if not bool(result.get("ok",false)):
     _notify(str(result.get("error",_tr("ui.issue.failed", "澶勭悊澶辫触"))))
     return
    var receipt:Dictionary=result.get("applied",{})
    detail.text=str(receipt.get("note",_tr("ui.issue.recorded", "结果已记录。")))
    if not bool(result.get("deferred",false)):
     list.remove_item(i)
     events.remove_at(i)
    for item in responses.get_children():
     item.queue_free()
    _refresh_all())
   button.tooltip_text=_response_text(action,"desc",str(action.get("desc","")))+"\n"+_response_text(action,"risk",str(action.get("risk","")))
   responses.add_child(button))

func _show_report_tool() -> void:
  _tool_window("reports_tool",_tr("ui.window.reports", "璁板綍 路 鏈鍥炴墽"),Vector2(720,190),Vector2(560,500),_build_report_tool)

func _build_report_tool(col:VBoxContainer) -> void:
  col.add_child(_wrap(_tr("ui.record.model_note", "先看结果，再核对来源；模型草稿不是原始事实。"),12,C.muted))
  var list:=ItemList.new();list.custom_minimum_size.y=180;col.add_child(list)
  var detail:=_rich(Vector2(0,150));col.add_child(detail)
  var reports:Array=sim.state.get("reports",[])
  for r in reports:list.add_item("%s / %s" % [str(r.get("source","")),str(r.get("speaker_kind",""))])
  list.item_selected.connect(func(i):
   if i>=0 and i<reports.size():
    detail.text=_report_view(reports[i])
    guide.accept("inspect_report"))
  col.add_child(_button("打开完整来源页",_show_reports))

func _show_management_tool() -> void:
  if not _tutorial_action_allowed(["inspect_facilities"]):return
  var management:=_tool_window("management_tool",_tr("ui.window.management", "管理 · 设施与门禁"),Vector2(840,120),Vector2(460,420),_build_management_tool)
  if tutorial_mode and is_instance_valid(management) and _tutorial_step_event()=="inspect_facilities":
   guide.set_target_override("设施权限")

func _build_management_tool(col:VBoxContainer) -> void:
  col.add_child(_wrap(_tr("ui.management.live_hint","设施和门禁只在规划阶段修改；执行中的路径会继续按真实状态核对。"),13,C.muted))
  var access_button:=_localized_button("ui.management.access",_show_room_access)
  access_button.set_meta("tutorial_id","设施权限")
  col.add_child(access_button)
  col.add_child(_localized_button("ui.management.dispatch",_show_dispatch))
  col.add_child(_localized_button("ui.management.schedule",_show_schedule_preview))

func _observe_now() -> void:
 _show_psyche()


func _move_to_selected() -> void:
 if selected_id.is_empty():return
 world.follow_actor=true
 world.focus_person(selected_id)
 _refresh_console()


## 鍏ㄥ睆鍞竴鐨勭孩鐐瑰嚭鍙ｏ細寰呭姙鎬绘暟 + 涓夌骇涓ラ噸搴?+ 璺熼殢鐘舵€?+ 搴曟爮涓夋潯銆?
## 涓夌骇鏄犲皠鐢ㄧ殑鏄湡瀛楁锛氱梾寮?sick) / 鏈厤缁?unserved) / 鐭己绱Н(shortage_streak)銆?
func _refresh_badges() -> void:
 if notification_badge==null:return
 var pending_raw=sim.state.get("pending_pickups",0)
 var pending:int=(pending_raw as Array).size() if pending_raw is Array else int(pending_raw)
 pending+=int(sim.state.get("unserved",0))
 pending+=(sim.state.get("locked_rooms",{}) as Dictionary).size()
 pending+=int(current_events.size()) if sim.state.phase=="review" else 0
 notification_badge.text="● %d" % pending
 notification_badge.visible=pending>0

## 鍏煎鏃у叆鍙ｅ悕锛氶攣瀹氳窡闅忎粛鐒跺彧鏀瑰彉闀滃ご锛屼笉鏇垮眳姘戝仛鍐冲畾銆?
func _lock_follow() -> void:
 if selected_id.is_empty():
  _select_first_person()
 _move_to_selected()


func _refresh_console() -> void:
 _refresh_badges()
 if is_instance_valid(issue_card_button):
  var issue_count:int=sim.pending_events().size()
  issue_card_button.visible=issue_count>0
  issue_card_button.text=_tr("ui.issue.count", "寰呭鐞嗕簨鍔?%d") % issue_count
  issue_card_button.add_theme_color_override("font_color",C.amber if issue_count>0 else C.text)
 var pend:Array=sim.state.get("pending_pickups",[])
 var unserved:=int(sim.state.get("unserved",0))
 var sick:=0
 var dead:=0
 var shortage:=0
 for p in sim.state.residents:
  if bool(p.get("dead",false)):
   dead+=1
  elif bool(p.get("sick",false)):
   sick+=1
  if int(p.get("shortage_streak",0))>0:
   shortage+=1
 var total:=pend.size()+unserved
 if is_instance_valid(todo_badge):
  todo_badge.text=_tr("ui.status.pending_count", "%d 待确认")%total
  var worst:=C.muted
  if sick>0 or dead>0:worst=C.bad
  elif unserved>0:worst=C.amber
  todo_badge.add_theme_color_override("font_color",worst)
 if is_instance_valid(tier_label):
  tier_label.text="伤亡 %d · 未满足供给 %d · 短缺连续段 %d"%[sick+dead,unserved,shortage]
  tier_label.add_theme_color_override("font_color",C.bad if (sick+dead)>0 else (C.amber if unserved>0 else C.muted))
 if is_instance_valid(follow_label):
  if world!=null and world.follow_actor and not selected_id.is_empty():
   follow_label.text="● 跟随 "+_name_of(selected_id)
  else:
   follow_label.text="★ 跟随 你"
 if is_instance_valid(bar_crit):
  bar_crit.text=_tr("ui.status.casualties", "病弱 %d · 死亡 %d")%[sick,dead]
  bar_crit.visible=(sick+dead)>0
  bar_crit.add_theme_color_override("font_color",C.bad if (sick+dead)>0 else C.muted)
 if is_instance_valid(bar_warn):
  bar_warn.text=_tr("ui.status.unserved", "未满足供给 %d")%unserved
  bar_warn.visible=unserved>0
  bar_warn.add_theme_color_override("font_color",C.amber if unserved>0 else C.muted)
  if is_instance_valid(bar_ok):bar_ok.hide()
 if is_instance_valid(bar_ok):
  bar_ok.text=_tr("ui.status.order", "秩序 %d")%int(sim.state.get("order",0))
 if is_instance_valid(tempo_label):
  if modal!=null:
   tempo_label.text=_tr("ui.status.interacting", "不计时 · 正在交互")
   tempo_label.add_theme_color_override("font_color",C.accent)
  elif ecology.running:
   tempo_label.text=_tr("ui.status.running", "推进中")
   tempo_label.add_theme_color_override("font_color",C.accent)
  else:
   tempo_label.text=_tr("ui.status.paused", "停表 · 等 %d 项处理")%maxi(total,0)
   tempo_label.add_theme_color_override("font_color",C.amber)


func _name_of(pid:String) -> String:
 for p in sim.state.residents:
  if str(p.get("id",""))==pid:
   return str(p.get("name",""))
 return ""


## 鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€ 绗洓椤碉細娑岀幇浜嬩欢 鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€
## 姣忔鍚屾椂鏈夎嫢骞蹭欢浜嬪湪鍙戠敓锛岀帺瀹跺彧鑳藉鐞嗗叾涓竴浠躲€?
## 涓嶅鐞嗙殑浼氳嚜宸辨伓鍖栤€斺€旇繖鏄€屾病鏈夊€掕鏃讹紝浣嗗爢绉細瑕佸懡銆嶇殑钀界偣銆?
func _build_events_tab(parent:Node) -> void:
 var box=_frame(_tr("ui.events.title","浜嬪姟 / 鏈鍚屾椂鍙戠敓鐨勪簨"),parent)
 box.get_parent().name="事件"
 box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL
 box.get_parent().size_flags_vertical=SIZE_EXPAND_FILL
 box.add_child(_wrap(_tr("ui.events.description","同一段里几件事一起发生，你只能处理其中一件。"),13,C.muted))
 var split=HBoxContainer.new();split.add_theme_constant_override("separation",10);split.size_flags_vertical=SIZE_EXPAND_FILL;box.add_child(split)
 var left=VBoxContainer.new();left.custom_minimum_size.x=330;left.size_flags_vertical=SIZE_EXPAND_FILL;split.add_child(left)
 event_list=ItemList.new();event_list.set_meta("tutorial_id","事件列表");event_list.size_flags_vertical=SIZE_EXPAND_FILL;event_list.custom_minimum_size=Vector2(320,320)
 event_list.item_selected.connect(_on_event_selected);left.add_child(event_list);event_confirm_button=_make_confirm_event_button(left)
  
  
  
  
  
 var right=VBoxContainer.new();right.size_flags_horizontal=SIZE_EXPAND_FILL;right.size_flags_vertical=SIZE_EXPAND_FILL;split.add_child(right)
 event_detail=_rich(Vector2(420,180));event_detail.add_theme_font_size_override("normal_font_size",14);right.add_child(event_detail)
 right.add_child(_localized_label("ui.events.respond",12,C.accent))
 var scroll=ScrollContainer.new();scroll.custom_minimum_size.y=170;scroll.size_flags_vertical=SIZE_EXPAND_FILL;right.add_child(scroll)
 event_response_box=VBoxContainer.new();event_response_box.size_flags_horizontal=SIZE_EXPAND_FILL;event_response_box.add_theme_constant_override("separation",5);scroll.add_child(event_response_box)
 var free_row=HBoxContainer.new();free_row.add_theme_constant_override("separation",6);right.add_child(free_row)
 event_free_input=LineEdit.new();event_free_input.placeholder_text=_tr("ui.events.free_input_hint","或者自己写一句：先别点破，把负荷降下来");event_free_input.size_flags_horizontal=SIZE_EXPAND_FILL;free_row.add_child(event_free_input)
 free_row.add_child(_localized_button("ui.events.free_input",_submit_free_event_response))

func _make_confirm_event_button(parent:Node) -> Button:
 var button:=_button(_tr("tutorial.event.confirm","查看选中事件，继续 →"),_confirm_selected_tutorial_event)
 button.name="ConfirmTutorialEvent"
 button.set_meta("tutorial_id","确认事件")
 button.visible=false
 parent.add_child(button)
 return button

func _confirm_selected_tutorial_event() -> void:
 if not tutorial_mode or _tutorial_step_event()!="inspect_event":return
 var selected_items:=event_list.get_selected_items()
 if selected_items.is_empty():
  _notify(_tr("tutorial.event.select_first","先选择固定教学事件。"))
  return
 _on_event_selected(int(selected_items[0]))
 event_confirm_button.visible=false

func _on_event_selected(index:int) -> void:
 var events:Array=sim.pending_events().duplicate()
 if tutorial_mode:
  events.sort_custom(func(a,b):return bool(a.get("tutorial_fixed",false)) and not bool(b.get("tutorial_fixed",false)))
 if tutorial_mode and _tutorial_step_event()!="inspect_event":return
 if index<0 or index>=events.size():
  return
 var chosen:Dictionary=events[index]
 if tutorial_mode and _tutorial_step_event()=="inspect_event" and not bool(chosen.get("tutorial_fixed",false)):
  _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))
  return
 event_selected_id=str(chosen.get("id",""))
 guide.accept("inspect_event")
 event_confirm_button.visible=false
 _refresh_event_detail()

func _refresh_events_tab() -> void:
 if event_list==null:return
 var events:Array=sim.pending_events().duplicate()
 if tutorial_mode:
  events.sort_custom(func(a,b):return bool(a.get("tutorial_fixed",false)) and not bool(b.get("tutorial_fixed",false)))
 event_list.clear();event_confirm_button.visible=false;
  
 for e in events:
  var ed:Dictionary=e
  var label:=_tr("tutorial.conflict.label", "闂ㄥ巺浜ゆ帴浜夋墽") if bool(ed.get("tutorial_fixed",false)) else str(ed.get("label",""))
  var tag := "%s · 严重度 %.0f%% · 已持续 %d 段" % [label,float(ed.get("severity",0.0))*100.0,int(ed.get("age",0))]
  event_list.add_item(tag)
  var keep:=-1
  if tutorial_mode and _tutorial_step_event()=="inspect_event":
   event_selected_id=""
   event_list.deselect_all();event_confirm_button.visible=true;guide.set_target_override("确认事件")
   _refresh_event_detail()
   return
 if events.is_empty():
  event_list.add_item("本段没有需要处理的事")
  event_selected_id=""
  if event_detail!=null:
   event_detail.text="[color=#7f9390]"+_tr("ui.events.safe_empty","没有人被逼到那一步。这不等于条件已经安全。")+"[/color]"
  if event_response_box!=null:
   for c in event_response_box.get_children():
    c.queue_free()
  return
   
  if tutorial_mode and _tutorial_step_event()=="inspect_event":
   # await explicit event selection
   event_selected_id=""
   #event_list.deselect_all();event_confirm_button.visible=true;guide.set_target_override("确认事件")
   _refresh_event_detail()
   return
  
  
  var keep:=-1
 var selected_event_index:int=-1
 for i in range(events.size()):
  if str((events[i] as Dictionary).get("id",""))==event_selected_id:
   selected_event_index=i
   break
 if selected_event_index<0:
  selected_event_index=0
  event_selected_id=str((events[0] as Dictionary).get("id",""))
 event_list.select(selected_event_index)
 _refresh_event_detail()

func _response_text(resp:Dictionary, field:String, fallback:String="") -> String:
 var kind:=str(resp.get("kind",resp.get("id","direct")))
 return _tr("ui.event.response."+kind+"."+field,fallback if not fallback.is_empty() else str(resp.get(field,"")))

func _linked_event_quote(event:Dictionary)->Dictionary:
  var event_people:Array=[str(event.get("a","")),str(event.get("b",""))]
  var event_turn:=int(event.get("report_turn",-1))
  if event_turn<0:return {}
  var best:Dictionary={}
  for raw in sim.state.get("reports",[]):
   var report:Dictionary=raw
   if str(report.get("kind",""))!="self" or str(report.get("speaker_kind",""))!="resident":continue
   if int(report.get("turn",-2))!=event_turn:continue
   var linked:=false
   for pid in report.get("people",[]):
    if event_people.has(str(pid)):linked=true
   if linked and not str(report.get("text","")).strip_edges().is_empty():best=report
  return best

func _event_quote_block(event:Dictionary)->String:
  var report:=_linked_event_quote(event)
  if report.is_empty():
   return "\n\n[color=#7f9390]%s[/color]" % _tr("ui.events.quote_empty","本段没有与涉事居民关联的访谈原话。现场观察不会替他们发言。")
  var event_people:Array=[str(event.get("a","")),str(event.get("b",""))]
  var speaker_id:=""
  for pid in report.get("people",[]):
   if event_people.has(str(pid)):
    speaker_id=str(pid)
    break
  var speaker:=str(sim.resident(speaker_id).get("name","居民"))
  var quote:=DIALOGUE_TEXT.escape_bbcode(str(report.get("text","")))
  var source:=_tr("ui.events.quote_source","来源：%s · %s") % [str(report.get("source","正式访谈")),str(report.get("basis","访谈记录"))]
  return "\n\n[color=#d9b983]%s[/color]\n[i]“%s”[/i]\n[color=#7f9390]%s[/color]" % [_tr("ui.events.quote_title","本段访谈原话 · %s") % speaker,quote,source]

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
   event_detail.text="[color=#7f9390]"+_tr("ui.events.select","选一件事，先看现场记录和说法。")+"[/color]"
   return
  var event_template:String="[b]%s[/b]\n[color=#a4c6a8]%s[/color]\n\n[color=#d9b983]%s[/color]\n%s\n\n[color=#a4c6a8]%s[/color]\n%s\n[color=#7f9390]%s%s\n%s%s[/color]"
  var training_event:=bool(ev.get("tutorial_fixed",false))
  var event_label:=_tr("tutorial.conflict.label", "闂ㄥ巺浜ゆ帴浜夋墽") if training_event else str(ev.get("label",""))
  var situation:=_tr("tutorial.conflict.situation", "") if training_event else str(ev.get("situation",ev.get("text","")))
  var cause:=_tr("tutorial.conflict.cause", "") if training_event else str(ev.get("cause","设施状态或居民关系越过了阈值。"))
  var decision:=_tr("tutorial.conflict.decision", "") if training_event else str(ev.get("decision_hint","选择一种回应；结果会写回下一段状态。"))
  var source:=_tr("tutorial.conflict.source", "") if training_event else str(ev.get("source",""))
  var limit:=_tr("tutorial.conflict.limit", "") if training_event else str(ev.get("limit",""))
  event_detail.text=event_template % [event_label,situation,_tr("ui.events.cause","相关条件"),cause,_tr("ui.events.action","可以采取的回应"),decision,_tr("ui.events.source","记录来源："),source,_tr("ui.events.limit","尚不能说明："),limit]
  event_detail.text+=_event_quote_block(ev)
  var responses:Array=sim.event_responses(event_selected_id)
  if responses.is_empty():
   event_response_box.add_child(_wrap("这件事没法由你一个人解决。",12,C.muted))
   return
  for r in responses:
   var resp:Dictionary=r
   var response_label:=_response_text(resp,"label",str(resp.get("label","")))
   var response_preview:=_response_text(resp,"preview",str(resp.get("preview",resp.get("desc",""))))
   var b=_button(response_label,_apply_event_response.bind(str(resp.get("id",""))))
   b.custom_minimum_size.y=42
   b.tooltip_text=response_preview+"\n"+_response_text(resp,"desc",str(resp.get("desc","")))+"\n"+_tr("ui.event.response.cost","代价：")+_response_text(resp,"risk",str(resp.get("risk","")))
   b.set_meta("tutorial_id","事件回应")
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
 if not _tutorial_action_allowed(["respond_event"]):return
 if event_selected_id=="":
  return
 var res:Dictionary=sim.respond_event(event_selected_id,response_id)
 if not bool(res.get("ok",false)):
  _notify("无法处理：%s" % str(res.get("error","")))
  return
 guide.accept("respond_event")
 if bool(res.get("deferred",false)):
  _notify("你选择先不动。这件事还在这里，而且会继续变严重。")
 else:
  _notify("处理了。另一件事还在原地。")
 event_selected_id=""
 _refresh_all()

func _submit_free_event_response() -> void:
 if not _tutorial_action_allowed(["respond_event"]):return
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
 guide.accept("respond_event")
 _notify("你说了自己的话，它被记成一次具体的应对。")
 event_selected_id=""
 _refresh_all()
func _build_inspector(parent:Node) -> void:
 var col=_frame("OBSERVE / 人物与行动",parent)
 col.get_parent().name="人物"
 col.get_parent().custom_minimum_size.x=316
 col.get_parent().size_flags_vertical=SIZE_EXPAND_FILL
 col.get_parent().size_flags_horizontal=SIZE_SHRINK_END
 person_name=_label("",26,C.text);col.add_child(person_name)
 person_role=_wrap("",13,C.muted);col.add_child(person_role)
 activity=_wrap("",14,C.amber);activity.custom_minimum_size.y=38;col.add_child(activity)
 var needrow=HBoxContainer.new();col.add_child(needrow)
 needrow.add_child(_label("鐤插姵浼拌",12,C.muted))
 fatigue=ProgressBar.new();fatigue.show_percentage=false;fatigue.custom_minimum_size=Vector2(110,10);fatigue.size_flags_horizontal=SIZE_EXPAND_FILL;needrow.add_child(fatigue)
 needs=_label("",12,C.muted);needrow.add_child(needs)
 person_copy=_rich(Vector2(285,115));person_copy.add_theme_font_size_override("normal_font_size",14);col.add_child(person_copy)
 col.add_child(_label("主要安排 / 可被拒绝或替代",12,C.accent))
 var tasks=[]
 # 涓嬫媺閲屼袱绉嶅彨娉曞苟鎺掞細妗ｆ涓婃€庝箞鍐?/ 瀹為檯鍦ㄥ仛浠€涔?
 for key in SIM.TASK_ORDER:tasks.append("%s · %s" % [SIM.TASKS[key].label,SIM.TASKS[key].get("lived","")])
 task_select=_option(tasks,_change_task);col.add_child(task_select)
 approach_select=_option(SIM.APPROACH_LABELS,_change_approach);col.add_child(approach_select)
 var buttons=HBoxContainer.new();col.add_child(buttons)
 buttons.add_child(_button("璺熼殢姝や汉",func():world.follow_actor=not world.follow_actor;world.focus_person(selected_id)))
 buttons.add_child(_button("鍒嗗舰缁忛獙鍥捐氨",_show_graph))
 buttons.add_child(_button("鍜屼粬璋堣皥",_open_talk))
 var dispatch=_button("璋冨害涓庢潈闄? /  鍏ㄤ綋瀹夋帓",_show_dispatch);col.add_child(dispatch)
 col.add_child(_button("鏈璇佽瘝  /  鏉ユ簮瀵圭収",_show_reports))
        
## 鍏ㄥ眬寮曞鏉★細甯搁┗鍦ㄦ椂娈垫潯涓婃柟锛屽垏椤电涔熶笉浼氭秷澶便€?
## 涔嬪墠寮曞鍗″彧鍦ㄣ€屼汉鐗┿€嶉〉閲岋紝鐜╁涓€鍒囧埌鍦烘櫙椤靛氨鐪嬩笉鍒颁笅涓€姝ヨ鍋氫粈涔堚€斺€?
## 杩欐槸"瀹炴満寮曞娌″仛瀹?鏈€鐩存帴鐨勪竴澶勩€?
func _build_focus_panel(parent:Node) -> void:
 focus_panel=PanelContainer.new()
 var focus_style:=_style(Color("1a2b2b"),Color("698971"),4)
 focus_style.content_margin_top=0
 focus_style.content_margin_bottom=0
 focus_panel.add_theme_stylebox_override("panel",focus_style)
 parent.add_child(focus_panel)
 var row=HBoxContainer.new();row.add_theme_constant_override("separation",10);focus_panel.add_child(row)
 var col=VBoxContainer.new();col.size_flags_horizontal=SIZE_EXPAND_FILL;row.add_child(col)
 var title_row=HBoxContainer.new();title_row.add_theme_constant_override("separation",8);col.add_child(title_row)
 focus_title=_label("当前关注点",12,C.accent);title_row.add_child(focus_title)
 focus_danger=_label("鈿?鐢熷瓨椋庨櫓鍗囩骇",11,C.bad);focus_danger.visible=false;title_row.add_child(focus_danger)
 focus_pin=_button("⌖",_toggle_focus_pin);focus_pin.custom_minimum_size=Vector2(26,22);focus_pin.tooltip_text="锁定当前焦点";title_row.add_child(focus_pin)
 focus_copy=_wrap("等待本局资源和名单同步。",10,C.text);focus_copy.custom_minimum_size.y=16;focus_copy.autowrap_mode=TextServer.AUTOWRAP_OFF;focus_copy.clip_text=true;focus_copy.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;col.add_child(focus_copy)
 focus_metrics=_label("",9,C.muted);focus_metrics.clip_text=true;focus_metrics.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;col.add_child(focus_metrics)
 focus_action=_button("鏌ョ湅",_follow_focus);focus_action.custom_minimum_size=Vector2(168,30);row.add_child(focus_action)

func _refresh_focus_panel() -> void:
 if not is_instance_valid(focus_panel) or sim==null:
  return
 var automatic:Dictionary=sim.focus_view()
 if automatic.is_empty():
  return
 var pinned:Dictionary=sim.state.get("focus_pin",{})
 var is_pinned:=not pinned.is_empty()
 var focus:Dictionary=pinned if is_pinned else automatic
 var emergency:=int(automatic.get("priority",0))>=88 and str(automatic.get("id",""))=="survival"
 focus_panel.visible=emergency
 _focus_action_id=str(focus.get("action_id","resources"))
 var focus_id:=str(focus.get("id","orientation"))
 focus_title.text=_tr("ui.focus.heading", "关注 %s · 优先级 %d") % [_tr("ui.focus."+focus_id,str(focus.get("title","当前状态"))),int(focus.get("priority",0))]
 focus_danger.visible=emergency
 focus_pin.text="🔒" if is_pinned else "⌖"
 focus_pin.tooltip_text="解除玩家焦点锁定" if is_pinned else "锁定当前焦点；生存高危仍会独立提示"
 focus_copy.text=_tr("ui.focus.reason."+focus_id,str(focus.get("reason",""))) if locale.locale=="en" else str(focus.get("reason",""))
 focus_copy.tooltip_text=sim.narrator_hint() if sim.has_method("narrator_hint") else ""
 if is_pinned and str(pinned.get("id",""))!=str(automatic.get("id","")):
  focus_copy.text += "\n（当前焦点已锁定；自动排序建议已变化。）"
 if emergency and (not is_pinned or str(pinned.get("id",""))!="survival"):
  focus_copy.text += "\n⚠ 生存优先风险已升级；锁定不阻止你查看。"
 var m:Dictionary=focus.get("metrics",{})
 focus_metrics.text=_tr("ui.focus.metrics","饭%d段 · 水%d段 · 病弱%d · 未满足%d · 事件%d · 平均疲劳%d") % [int(m.get("food_runway",0)),int(m.get("water_runway",0)),int(m.get("sick",0)),int(m.get("unmet",0)),int(m.get("pending",0)),int(m.get("avg_fatigue",0))]
 focus_action.text=_tr("ui.focus.open", "查看")
 focus_action.tooltip_text=str(focus.get("next_action","查看当前焦点"))
 focus_action.disabled=ecology.running or sim.state.finished
 focus_panel.modulate=Color("fff0d0") if int(focus.get("priority",0))>=88 else Color.WHITE

func _toggle_focus_pin() -> void:
 if sim==null:return
 var current:Dictionary=sim.state.get("focus_pin",{})
 if current.is_empty():
  sim.state["focus_pin"]=sim.focus_view().duplicate(true)
 else:
  sim.state.erase("focus_pin")
 _refresh_focus_panel()

func _follow_focus() -> void:
 match _focus_action_id:
  "resources":
   _tool_window("inventory_tool","资源压力 · 预计消耗",Vector2(170,120),Vector2(430,360),_build_inventory_tool)
  "events":
   _show_event_tool()
  "person":
   _show_resident_inspector()
  _:
   _goto_tab("场景")
   _pulse_target("底部人物卡")


func _build_guide_bar(parent:Node) -> void:
 # 寮曞鏉″父椹诲湪鐘舵€佹潯杩欎竴琛岄噷銆?
 # 鍘熷洜锛氬畠鍘熸潵鍗曠嫭鍗犱竴琛岋紙49px锛夛紝鎶?3D 鍦烘櫙鍘嬪埌 36% 楂樺害锛?
 # 鑰岄獙鏀惰姹?鍦烘櫙鏄富鍖哄煙"锛?40%锛夈€傛斁杩涘悓涓€琛屾棦涓嶉伄鍦烘櫙锛屽張淇濊瘉鍒囬〉绛鹃兘鐪嬪緱瑙併€?
 guide_bar=PanelContainer.new()
 var bar_style:=_style(Color("25332d"),Color("698971"),4)
 bar_style.content_margin_top=2;bar_style.content_margin_bottom=2
 bar_style.content_margin_left=8;bar_style.content_margin_right=8
 guide_bar.add_theme_stylebox_override("panel",bar_style)
 parent.add_child(guide_bar)
 var row=HBoxContainer.new();row.add_theme_constant_override("separation",6)
 guide_bar.add_child(row)
 guide_bar_progress=_label("",11,C.accent);guide_bar_progress.custom_minimum_size.x=34;row.add_child(guide_bar_progress)
 guide_bar_title=_label("",12,C.text);guide_bar_title.custom_minimum_size.x=150;row.add_child(guide_bar_title)
 guide_bar_hint=_label("",11,C.muted);guide_bar_hint.custom_minimum_size.x=210
 guide_bar_hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;guide_bar_hint.clip_text=true
 row.add_child(guide_bar_hint)
 var skip_btn=_localized_button("tutorial.skip",func():guide.skip();_refresh_guide())
 skip_btn.visible=not tutorial_mode
 skip_btn.custom_minimum_size.y=22;skip_btn.add_theme_font_size_override("font_size",11);row.add_child(skip_btn)
 var redo_btn=_localized_button("tutorial.restart",func():guide.restart();_refresh_guide())
 redo_btn.visible=not tutorial_mode
 redo_btn.custom_minimum_size.y=22;redo_btn.add_theme_font_size_override("font_size",11);row.add_child(redo_btn)
func _pulse_target(target:String) -> void:
 var node:Control=null
 match target:
   "鍙充晶浠诲姟涓嬫媺":node=task_select
   "鐗╄祫鍏ュ彛":node=inventory_button
   "涓昏瀹夋帓":node=task_select
   "开始本段":node=begin_button
   "鐜板満璁板綍":node=event_tape
   "鏈鎶ュ憡":node=report_list
   "浜嬩欢鍒楄〃":node=event_list
   "鏈璇佽瘝":node=report_list
   "进入下一段":node=next_button
   "底部人物卡":node=roster.values()[0] if not roster.is_empty() else null
 if node==null or not is_instance_valid(node):
  return
 var tw=create_tween()
 tw.set_loops(2)
 tw.tween_property(node,"modulate",Color(1.45,1.45,1.25),0.18)
 tw.tween_property(node,"modulate",Color.WHITE,0.18)

## 鍙充晶鏁版嵁鏍忥細8 涓暟瀛?+ 居民琛?+ 鎴块棿琛ㄣ€?
## 瀹藉害 520px锛氬啀瀹戒細鎶?3D 鍦烘櫙鍘嬪埌"涓诲尯鍩?楠屾敹绾匡紙55%锛変互涓嬨€?
func _build_data_dock(parent:Node) -> void:
 data_dock=DOCK.new()
 data_dock.custom_minimum_size.x=520
 data_dock.size_flags_vertical=SIZE_EXPAND_FILL
 parent.add_child(data_dock)
 _dock_rooms=[]
 for r in _dock_room_defs():
  _dock_rooms.append(r)
 data_dock.build(_dock_rooms)
 data_dock.assign_requested.connect(_on_dock_assign)
 data_dock.resident_picked.connect(_select_person)

## 鎴块棿娓呭崟锛氫紭鍏堢敤鍦烘櫙閲岀殑鍒嗗尯锛涙嬁涓嶅埌鏃堕€€鍥炲唴缃叚鍖?

## board 鏄绾ц缃瓧鍏革紱居民琛屽湪 board["assignments"] 涓嬮潰銆?
## 涔嬪墠 UI 鐩存帴鐢?board[pid] 璇诲啓锛屾棦璇讳笉鍒板張姹℃煋浜嗚缃€?
## 浠诲姟 鈫?鍒嗗尯锛堥『搴忓悓 pcg_habitat.ZONE_NAMES锛?
func _task_zone(task:String) -> int:
 match task:
  "ration":return 1
  "water","maintenance":return 2
  "archive":return 3
  "isolated","isolation":return 4
  "liaison":return 5
  "care","rest","sleep":return 0
  _:return -1


func _board_row(pid: String) -> Dictionary:
 var asg: Dictionary = board.get("assignments", {}) if board.get("assignments", null) is Dictionary else {}
 return asg.get(pid, {}) if asg.get(pid, null) is Dictionary else {}


func _board_set_row(pid: String, row: Dictionary) -> void:
 if not (board.get("assignments", null) is Dictionary):
  board["assignments"] = {}
 (board["assignments"] as Dictionary)[pid] = row

func _dock_room_defs() -> Array:
 var out:Array=[]
 if world!=null and world.has_method("zone_names"):
  var names:Dictionary=world.zone_names()
  for k in names:
   out.append({"id":str(k),"name":str(names[k])})
 if out.is_empty():
  out=[{"id":"private_01","name":"绉佸"},{"id":"dining_kitchen","name":"椁愬帹"},
   {"id":"maintenance","name":"缁翠慨"},{"id":"archive","name":"妗ｆ"},
   {"id":"vestibule_a","name":"闂ㄥ巺"},{"id":"common_court","name":"鍏尯"}]
 return out

func _on_dock_assign(resident_id:String,room_id:String) -> void:
 var row:Dictionary=_board_row(resident_id)
 row["zone"]=room_id
 _board_set_row(resident_id,row)
 # 娉ㄦ剰锛歴tate.actor_positions 瀛樼殑鏄笘鐣屽潗鏍囷紙Vector2锛夛紝涓嶆槸鎴块棿 id銆?
 # 杩欓噷鍙啓"鎰忓浘"鍒?board锛屽苟璁╅暅澶磋窡杩囧幓锛涘潗鏍囩敱鐢熸€佸悓姝ヨ礋璐ｃ€?
 var zone_index:=_zone_index(room_id)
 if zone_index>=0 and world!=null:
  world.focus_zone(zone_index)
 _notify("宸叉妸 %s 娲惧線 %s" % [_resident_name(resident_id),_zone_name(room_id)])
 _select_person(resident_id)
 _refresh_all()
 if world!=null and world.has_method("refresh_people"):
  world.refresh_people()

func _resident_name(id:String) -> String:
 for p in sim.state.residents:
  if str(p.id)==id:return str(p.name)
 return id

func _zone_index(id:String) -> int:
 for i in range(_dock_rooms.size()):
  if str((_dock_rooms[i] as Dictionary).get("id",""))==id:
   return i
 return -1

func _zone_name(id:String) -> String:
 for z in _dock_rooms:
  if str(z.get("id",""))==id:return str(z.get("name",""))
 return id

## 姣忎釜居民褰撳墠鐨勯闄╃瓑绾э紙0 琛ㄧず娌℃湁寰呭鐞嗕簨浠讹級
## 浜嬩欢缁撴瀯锛歿a, b, severity, age, state, dominant, template}
## severity = 妯℃澘涓ラ噸搴?x 寮犲姏 x 1.5锛屽疄娴?0.2-1.1
## 浜嬩欢妯℃澘 鈫?璐寸焊鍐呴儴绫诲瀷鍥炬爣
## 浠诲姟 id 鈫?鏈烘瀯涓枃璇存硶锛坰im.TASKS 閲岀殑 label锛夛紱鏈煡鍒欏師鏍疯繑鍥?
## 鍑哄嫟鐜囷細鏈琚畨鎺掍簡宀椾綅鐨勪汉 / 鍦ㄥ唽鏈浜＄殑浜?
func _attendance_pct() -> int:
 var total:=0
 var worked:=0
 for p in sim.state.residents:
  if bool(p.get("dead",false)):continue
  total+=1
  var row:Dictionary=_board_row(str(p.id))
  if str(row.get("task",""))!="" and str(row.get("task",""))!="rest":
   worked+=1
 return int(round(float(worked)/float(maxi(1,total))*100.0))


func _task_label(task: String) -> String:
 if task=="":return "—"
 var t:Dictionary=sim.TASKS.get(task,{})
 return str(t.get("label",task))


func _sev_kind(tpl: String) -> String:
 match tpl:
  "competition", "seize", "take", "grab":return "seize"
  "misread", "misunderstanding":return "misread"
  "avoidance_standoff", "avoidance", "withdrawal":return "avoid"
  "boundary", "trespass", "escape":return "boundary"
  "self_harm", "selfharm":return "selfharm"
  _:return "conflict"


func _severity_map() -> Dictionary:
 var out:Dictionary={}
 var evs:Array=sim.pending_events()
 for e in evs:
  var d:Dictionary=e
  if str(d.get("state","pending"))!="pending":continue
  var sev:=float(d.get("severity",0.0))
  var hard:=str(d.get("dominant",""))=="浼ゅ" \
   or str(d.get("template","")) in ["injury","death","escape","violence"]
  for k in ["a","b"]:
   var pid2:=str(d.get(k,""))
   if pid2=="":continue
   var rec:Dictionary=out.get(pid2,{"sev":0.0,"count":0,"fresh":false,"hard":false,"type":"conflict"})
   if sev>=float(rec["sev"]):
    rec["type"]=_sev_kind(str(d.get("template","")))
   rec["sev"]=maxf(float(rec["sev"]),sev)
   rec["count"]=int(rec["count"])+1
   if int(d.get("age",0))==0:rec["fresh"]=true
   if hard:rec["hard"]=true
   out[pid2]=rec
 return out


## 闃堝€兼寜璁捐绋匡細<0.45 榛勫渾 / <0.65 姗欒 / <0.85 绾㈣彵 / 鍏朵綑榛戝叚杈?
## 榛戣壊鍙暀缁欐浜÷烽噸浼ぢ疯秺鐣岃繖绫荤‖浜嬩欢锛岄伩鍏嶆弧灞忛粦鑹插憡璀?
func _sev_level(rec:Dictionary) -> int:
 if bool(rec.get("hard",false)):return 4
 var v:=float(rec.get("sev",0.0))
 if v>=0.85:return 4
 if v>=0.65:return 3
 if v>=0.45:return 2
 return 1


func _actor_room_id(pid:String) -> String:
 if _pcg_habitat==null:return ""
 if ecology!=null and ecology.actors.has(pid):
  var a:Dictionary=ecology.actors[pid]
  var pos:Vector2=a.get("position",Vector2.ZERO)
  return str(_pcg_habitat.room_at(pos).get("archetype", ""))
 var ap:Dictionary=sim.state.get("actor_positions",{})
 if ap.has(pid):
  var raw:Array=ap[pid]
  if raw.size()>=2:
   return str(_pcg_habitat.room_at(Vector2(float(raw[0]),float(raw[1]))).get("archetype", ""))
 return ""

## 鎵撳紑正式访谈锛氬彧鏈夊疄闄呭埌杈捐璋堟埧闂存墠鍙繘鍏ャ€?
func _open_talk() -> void:
 var p:Dictionary=sim.resident(selected_id)
 if p.is_empty():return
 if sim.state.phase!="planning":
  _notify("正式访谈在规划阶段进行；先确认上一段报告并进入下一段。")
  return
 var room_arch:=_actor_room_id(selected_id)
 if room_arch not in ["interview_a","interview_b"]:
  _notify("尚未到达访谈房间。可在本段安排“记录核查 / 访谈”，或委派居民先行到场。")
  return
 var actor_room:Dictionary=_pcg_habitat.room_at(ecology.actors[selected_id].get("position",Vector2.ZERO)) if ecology.actors.has(selected_id) else {}
 var actor_room_id:=str(actor_room.get("id",""))
 if actor_room_id!="" and _pcg_habitat.is_room_locked(actor_room_id):
  _notify("访谈房间当前被门禁限制，不能进入。")
  return
 if sim.hours_left(selected_id,4)<1:
  _notify("本段没有剩余访谈工时；请在下一段继续。")
  return
 var TW=load("res://talk_window.gd")
 if TW==null:
  return
 var w=TW.new()
 w.setup(p,{"fatigue":int(p.get("fatigue",0)),"trust":int(p.get("trust",0)),
  "anger":int(p.get("anger",0)),"sick":bool(p.get("sick",false)),
  "last_goal":str(_board_row(selected_id).get("task",""))},
  float(p.get("trust",0))/100.0,
  _memories_for(selected_id), _make_client(), _talk_world(selected_id))
 w.closed.connect(func(): pass)
 w.client_note = client_note
 w.exchanged.connect(_on_talk_exchange.bind(w))
 add_child(w)
 var ev0:Dictionary=sim.relation_of(selected_id)
 w.set_their_view("他对你：%s" % str(ev0.get("label","")))


## 涓€娆″線鏉ヨ惤璐︼細鏀广€屼粬瀵逛綘銆嶇殑浜旂淮锛屽苟鐣欎竴鏉¤兘杩涗笅娆″墠鏂囩殑璁板繂銆?
## 涓や欢浜嬪繀椤诲悓鏃跺彂鐢熲€斺€斿彧鏀规暟鍊硷紝浠栦笅娆¤闈㈣繕鏄櫧绾革紱鍙暀璁板繂锛屾€佸害涓嶄細鍙樸€?
func _on_talk_exchange(turn:Dictionary, w=null) -> void:
 if selected_id=="":return
 if sim.hours_left(selected_id,4)<1:
  _notify("本段访谈工时已用尽；这次交流没有落账。")
  return
 var fam:=str(turn.get("family",""))
 var verb:=str(turn.get("verb",""))
 var res:Dictionary=sim.apply_talk(selected_id,fam,verb)
 var p:Dictionary=sim.resident(selected_id)
 p["hours_used"] = int(p.get("hours_used",0)) + 1
 var sal:=2 if fam in ["forceful","defense","deceive"] else 1
 var reply:=str(turn.get("reply",""))
 var text:="你找他谈了一次"
 if verb!="" and reply!="":
  text="你说：%s；他回应：%s" % [verb,reply]
 sim.remember(selected_id,text,"talk",sal)
 sim._add_report(str(p.get("name",""))+" / 正式访谈","self",reply,[selected_id],"访谈笔录；对象已实际到达访谈房间","只覆盖本次交流，不代表完整心理事实。", "talk", "resident")
 for oid in _mentioned_present(reply,selected_id):
  sim.apply_mention(selected_id,oid)
  sim.remember(selected_id,"他提起了%s" % _resident_name(oid),"mention",1)
 if w!=null and w.has_method("set_their_view"):
  var ev:Dictionary=res.get("evaluation",{})
  w.set_their_view("他对你：%s" % str(ev.get("label","")))

## 瀵硅瘽鐢ㄧ殑鍦烘櫙涓婁笅鏂囷細瓒婄嚎鐨勫澧?+ 姝ゅ埢鍚屽尯鐨勪汉锛堝甫鍏崇郴璇嶄笌鐘舵€侊級銆?
## 涓嶅湪鍦虹殑浜轰笉鍐欒繘鍘烩€斺€斿啓浜嗘ā鍨嬪氨浼氬嚟绌鸿皥浠栥€?
func _talk_world(pid:String) -> Dictionary:
 var zone:=_actor_present_zone(pid)
 var present:Array=[]
 for p in sim.state.residents:
  var oid:=str(p.id)
  if oid==pid or bool(p.get("dead",false)):continue
  if zone<0 or _actor_present_zone(oid)!=zone:continue
  var rel:=float(sim.state.relationships.get(pid,{}).get(oid,50))/100.0
  present.append({"name":str(p.name),"relation":_rel_word(rel),"state":_state_word(p)})
 return {"stock":sim.player_registered_stock(),
  "pollution":int(sim.state.get("pollution",0)),
  "reliability":int(sim.state.get("reliability",100)),
  "order":int(sim.state.get("order",100)),
  "scrutiny":int(sim.state.get("scrutiny",0)),
  "present":present}


func _rel_word(v:float) -> String:
 if v>=0.65:return "还算说得来"
 if v>=0.45:return "没什么交情"
 return "涓嶅お瀵逛粯"


func _state_word(p:Dictionary) -> String:
 if bool(p.get("sick",false)):return "鐪嬬潃甯︾梾"
 if int(p.get("fatigue",0))>=60:return "一脸疲色"
 if int(p.get("anger",0))>=55:return "在生气"
 return ""


## 浠栬繖鍙ヨ瘽閲岀偣鍒颁簡璋侊細鍙**姝ゅ埢鍦ㄥ悓涓€鍒嗗尯**鐨勪汉锛屼笖涓嶅惈鑷繁銆?
## 鐢ㄦ埛纭鐨勮竟鐣屾槸"鍙彁鍦ㄥ満绗笁浜猴紝甯﹀皬骞呭叧绯诲彉鍖?鈥斺€斾笉鍦ㄥ満鐨勪汉涓嶇壍鍔ㄣ€?
func _mentioned_present(text:String,pid:String) -> Array:
 var out:Array=[]
 if text=="":return out
 var zone:=_actor_present_zone(pid)
 for p in sim.state.residents:
  var oid:=str(p.id)
  if oid==pid or bool(p.get("dead",false)):continue
  var nm:=str(p.name)
  if nm=="" or text.find(nm)<0:continue
  if zone<0 or _actor_present_zone(oid)==zone:
   out.append(oid)
 return out


## 鏈€杩戣蹇嗭細浼樺厛鍙栨湰娈电湡姝ｅ彂鐢熺殑瀵硅瘽锛屽叾娆℃墠鏄ぞ浜よ蹇嗗眰鐨勬棫鎽樿
func _memories_for(pid: String) -> Array:
 var out:Array=sim.memories_for(pid,5)
 if out.is_empty() and sim.has_method("social_memory"):
  var m=sim.social_memory()
  if m is Dictionary:
   var rows=m.get(pid,[])
   if rows is Array:
    for r in rows:
     out.append(str(r))
 return out


## 鎺ㄧ悊瀹㈡埛绔細鏈湴 ONNX 鍙敤灏辩敤锛屽惁鍒欐ā鏉垮厹搴?
## 涓婁竴娆?_make_client 鐨勭粨璁猴紙鐣岄潰鍙樉绀猴紝渚夸簬瀹氫綅涓轰綍娌＄敤涓婃ā鍨嬶級
var client_note := ""
## 鐢熸垚瀹㈡埛绔紦瀛橈細姣忔閮介噸寤轰細閲嶅璇绘枃浠朵笌璧峰瓙杩涚▼
var _gen_cached = null


func _gen_client():
 if _gen_cached == null:
  _gen_cached = _make_client()
 return _gen_cached


func _make_client():
 var IC=load("res://inference_client.gd")
 if IC==null:
  return null
 var c=IC.new()
 var exe_dir:=OS.get_executable_path().get_base_dir().replace("\\","/")
 # 鍙嶆枩鏉犺矾寰勪細琚?path_join 鎷兼垚娣峰悎鍒嗛殧绗︼紝FileAccess 璁や笉鍑烘潵
 var rt_dir:=exe_dir.path_join("rt")
 if not FileAccess.file_exists(rt_dir.path_join("python.exe")):
  rt_dir=exe_dir.path_join("runtime")
 var model:=exe_dir.path_join("models").path_join(str(IC.SUPPORTED_MODEL))
 var py:=rt_dir.path_join("python.exe")
 var side:=exe_dir.path_join("tools").path_join("onnx_sidecar.py")
 var tok:=exe_dir.path_join("models").path_join("tokenizer")
 # 寮€鍙戞€佸洖閫€锛氱洿鎺ュ湪浠撳簱閲岃窇鏃舵寚鍚戠爺绌朵晶鐨?venv / 閮ㄧ讲浜х墿
 if not FileAccess.file_exists(model):
  var dev_model:="res://../research/chinese-jev/deploy/laya.dyn.int8.onnx"
  var dev_py:="res://../research/chinese-jev/.venv-laya/Scripts/python.exe"
  var dev_tok:="res://../research/chinese-jev/models/CJ-Medical/tokenizer"
  var dev_side:="res://../tools/onnx_sidecar.py"
  if FileAccess.file_exists(dev_model) and FileAccess.file_exists(dev_py):
   model=ProjectSettings.globalize_path(dev_model)
   py=ProjectSettings.globalize_path(dev_py)
   tok=ProjectSettings.globalize_path(dev_tok)
   side=ProjectSettings.globalize_path(dev_side)
 # 瀵硅瘽渚ц溅锛歭lama.cpp + GGUF锛堝瓨鍦ㄦ墠鍚敤锛?
 var chat_side:=exe_dir.path_join("tools").path_join("chat_sidecar.py")
 var chat_dev:=ProjectSettings.globalize_path("res://../tools/chat_sidecar.py")
 if not FileAccess.file_exists(chat_side) and FileAccess.file_exists(chat_dev):
  chat_side=chat_dev
 var gguf:=exe_dir.path_join("models_chat").path_join("qwen2.5-1.5b-instruct-q4_k_m.gguf")
 var gguf_dev:=ProjectSettings.globalize_path("res://../deliverables/models_chat/qwen2.5-1.5b-instruct-q4_k_m.gguf")
 if not FileAccess.file_exists(gguf) and FileAccess.file_exists(gguf_dev):
  gguf=gguf_dev
 if FileAccess.file_exists(py) and FileAccess.file_exists(chat_side) and FileAccess.file_exists(gguf):
  c.configure_chat(py, chat_side)
 if FileAccess.file_exists(model) and FileAccess.file_exists(py):
  c.configure_onnx(py, side, model, tok)
  c.set_transport("local-onnx")
  client_note="本地 ONNX 决策模型 · %s" % model
 else:
  c.set_transport("local")
  var why:Array=[]
  if not FileAccess.file_exists(model):why.append("缺少模型：%s"%model)
  if not FileAccess.file_exists(py):why.append("缺少运行时：%s"%py)
  client_note="模板兜底：%s" % "；".join(why)
 return c


func _pickup_rows() -> Array:
 var out:Array=[]
 for p in sim.state.get("pending_pickups", []):
  var d:Dictionary=p
  var id:=str(d.get("id",""))
  var cap:=1
  var used:=0
  if sim.econ!=null:
   cap=sim.econ.stack_cap(id)
   used=sim.econ.count(id)
  out.append({"id":id,"name":str(d.get("name",id)),
   "room":sim._room_label(str(d.get("room",""))),
   "turn":int(d.get("turn",0)),"rarity":"anomaly",
   "stack_used":used,"stack_cap":cap})
 return out


func _open_pickups(_id: String = "") -> void:
 var rows:=_pickup_rows()
 if rows.is_empty():
  _toast("娌℃湁寰呯‘璁ょ殑涓滆タ")
  return
 var CARD=load("res://pickup_card.gd")
 if CARD==null:
  return
 var card=CARD.new()
 card.setup(rows)
 card.decided.connect(func(pid:String, accept:bool):
  if accept:
   sim.accept_pickup(pid)
   _toast("已撤回：%s" % pid, "ok")
  else:
   sim.dismiss_pickup(pid)
   _toast("留在原地：%s" % pid)
  _refresh_all())
 add_child(card)


func _toast(text: String, kind: String = "info") -> void:
 if toast_layer!=null and toast_layer.has_method("toast"):
  toast_layer.toast(text, kind)


func _dock_view() -> Dictionary:
 var res:Array=[]
 var counts:={}
 var sevmap:Dictionary=_severity_map()
 for p in sim.state.residents:
  var pid:=str(p.id)
  var row:Dictionary=_board_row(pid)
  var task:=str(row.get("task",""))
  var zid:=str(row.get("zone",""))
  # 娌℃湁鏄惧紡鍒嗛厤鏃舵寜"浠诲姟 鈫?鍒嗗尯"鍒ゅ畾锛涗换鍔℃湭鐭ュ啀閫€鍥炲疄闄呬綅缃?
  if zid=="" and world!=null:
   var zi:=-1
   zi=_task_zone(task)
   if zi<0 and world.has_method("zone_of_actor"):
    zi=int(world.zone_of_actor(pid))
   if zi<0 and world.has_method("zone_of_position"):
    var ap:Dictionary=sim.state.get("actor_positions",{})
    if ap.has(pid):
     var v=ap[pid]
     zi=int(world.zone_of_position(Vector2(float(v.x),float(v.y))))
   if zi>=0 and zi<_dock_rooms.size():
    zid=str((_dock_rooms[zi] as Dictionary).get("id",""))
  if zid!="":counts[zid]=int(counts.get(zid,0))+1
  var rec2:Dictionary=sevmap.get(pid,{})
  var sev:=0
  var sev_count:=0
  var sev_fresh:=false
  var sev_type:="conflict"
  if not rec2.is_empty():
   sev=_sev_level(rec2)
   sev_count=int(rec2.get("count",0))
   sev_fresh=bool(rec2.get("fresh",false))
   sev_type=str(rec2.get("type","conflict"))
  if bool(p.get("dead",false)):sev=4
  res.append({"id":pid,"name":str(p.name),"role":str(p.role),
   "sev":sev,"sev_count":sev_count,"sev_fresh":sev_fresh,"sev_type":sev_type,
   "role_short":str(p.role).split("_")[0],
   "room":_zone_name(zid) if zid!="" else "—",
   "status":("死亡" if bool(p.dead) else ("病" if bool(p.get("sick",false)) \
   else _task_label(task))),
   "fatigue":int(p.fatigue),"trust":int(p.trust),
   "sick":bool(p.get("sick",false)),"dead":bool(p.dead)})
 var pending:=0
 # 寰呭鐞嗕簨浠舵暟浠庣郴缁熸憳瑕佹嬁锛坓ame_shell 娌℃湁 systems 鎴愬憳锛屽彧鏈?sim 鐨勫皝瑁呮帴鍙ｏ級
 var summ:Dictionary=sim.systems_summary()
 pending=int(summ.get("pending",0))
 var trust_sum:=0.0
 for p in sim.state.residents:
  trust_sum+=float(p.trust)
 var n:=maxf(1.0,float(sim.state.residents.size()))
 var morale:=int(100.0*clampf(1.0-float(sim.state.unserved)/maxf(1.0,n*4.0),0.0,1.0))
 return {"kpis":{"round":"%d/%d" % [int(sim.state.turn),int(sim.state.shift)],
   "food":int(sim.state.stock.get("food",0)),
   "water":int(sim.state.stock.get("water",0)),
   "parts":int(sim.state.stock.get("parts",0)),
   "morale":morale,"pending":pending,
 "assessment":int(sim.state.get("assessment",0)),
 "order":int(sim.state.get("order",0)),
 "scrutiny":int(sim.state.get("scrutiny",0)),
 "reliability":int(sim.state.get("reliability",0)),
 "pollution":int(sim.state.get("pollution",0)),
 "attendance":_attendance_pct(),
   "unmet":int(sim.state.unserved),"trust":"%d" % int(trust_sum/n)},
  "residents":res,"rooms":counts,"selected":str(selected_id)}

func _refresh_dock() -> void:
 if not is_instance_valid(data_dock):return
 data_dock.refresh(_dock_view())

## 蹇嵎閿細绌烘牸鏆傚仠 / 1路2路3 鍊嶉€?/ Tab 鍒囬〉 / Esc 鍏崇獥 / Enter 寮€濮嬫垨涓嬩竴娈?
func _unhandled_input(event:InputEvent) -> void:
 if not (event is InputEventKey):
  return
 var k:InputEventKey=event
 if not k.pressed or k.echo:
  return
 match k.keycode:
  KEY_SPACE:
   _toggle_pause()
   get_viewport().set_input_as_handled()
  KEY_1:
   _set_speed(0.5)
   get_viewport().set_input_as_handled()
  KEY_2:
   _set_speed(1.0)
   get_viewport().set_input_as_handled()
  KEY_3:
   _set_speed(2.0)
   get_viewport().set_input_as_handled()
  KEY_TAB:
   _cycle_tab(1)
   get_viewport().set_input_as_handled()
  KEY_ESCAPE:
   if is_instance_valid(experience_frame):_close_experience_side()
   elif is_instance_valid(psyche_panel):_close_psyche_side()
   elif is_instance_valid(modal) and modal.visible:_close_modal()
   get_viewport().set_input_as_handled()
  KEY_ENTER, KEY_KP_ENTER:
   if is_instance_valid(next_button) and next_button.visible:
    next_button.pressed.emit()
    get_viewport().set_input_as_handled()
   elif is_instance_valid(begin_button) and begin_button.visible:
    begin_button.pressed.emit()
    get_viewport().set_input_as_handled()

func _set_speed(v:float) -> void:
 if ecology!=null and "speed" in ecology:
  ecology.speed=v
 _notify("倍速 %.1fx" % v)

func _cycle_tab(dir:int) -> void:
 if tutorial_mode:
  _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))
  return
 if not is_instance_valid(main_tabs):return
 var n:=main_tabs.get_tab_count()
 if n<=0:return
 main_tabs.current_tab=(main_tabs.current_tab+dir+n)%n

func _build_timebar(parent:Node) -> void:
 var panel=PanelContainer.new()
 var compact:=StyleBoxFlat.new()
 compact.bg_color=Color("15222b")
 compact.border_color=Color("3b565d")
 compact.set_border_width_all(1)
 compact.content_margin_left=8;compact.content_margin_right=8
 compact.content_margin_top=5;compact.content_margin_bottom=5
 panel.add_theme_stylebox_override("panel",compact)
 parent.add_child(panel)
 var col=VBoxContainer.new();panel.add_child(col)
 # v0.5.2 搴曟爮涓夌骇鐘舵€侊細鍙暀涓夋潯鈥斺€斾細姝讳汉 / 鏈変汉娌″悆涓?/ 娌″潖銆傝鐪嬪叏鎸囨爣杩涖€岀墿璧勩€嶃€?
 var status=HBoxContainer.new();status.add_theme_constant_override("separation",14);col.add_child(status)
 bar_crit=_label("病弱 0",11,C.bad);status.add_child(bar_crit)
 bar_warn=_label("鏈厤缁?0",11,C.amber);status.add_child(bar_warn)
 bar_ok=_label("绉╁簭 0",11,C.accent);status.add_child(bar_ok)
 _space(status)
 tempo_label=_label("鍋滆〃 路 绛変綘澶勭悊",11,C.amber);status.add_child(tempo_label)
 var row=HFlowContainer.new();row.add_theme_constant_override("h_separation",THEME.space("sm"));row.add_theme_constant_override("v_separation",4);col.add_child(row)
 begin_button=_localized_button("ui.shift.start",_begin_segment);begin_button.custom_minimum_size.x=132;row.add_child(begin_button)
 pause_button=_button(_tr("ui.shift.pause", "鈪?鏆傚仠"),_toggle_pause);row.add_child(pause_button)
 row.add_child(_localized_button("ui.shift.step",_single_step))
 var speeds=_option(["1 脳","2 脳","4 脳"],func(i):ecology.speed=[1.0,2.0,4.0][i]);speeds.custom_minimum_size.x=66;speeds.size_flags_horizontal=SIZE_SHRINK_END;row.add_child(speeds)
 time_slider=HSlider.new();time_slider.min_value=0;time_slider.max_value=ecology.duration;time_slider.step=.1;time_slider.size_flags_horizontal=SIZE_EXPAND_FILL;time_slider.custom_minimum_size.x=180;time_slider.value_changed.connect(_seek_time);row.add_child(time_slider)
 time_label=_label("00:00 / 02:00",13,C.amber);time_label.custom_minimum_size.x=113;row.add_child(time_label)
 row.add_child(_localized_button("ui.shift.present",_restore_present))
 next_button=_button(_tr("ui.shift.next_review", "读完报告 · 进入下一段 →"),_next_segment);next_button.set_meta("tutorial_id","进入下一段");next_button.custom_minimum_size.x=140;row.add_child(next_button)

func _surface_snapshot() -> Dictionary:
 var st:Dictionary=sim.player_registered_stock()
 return {"food":int(st.get("food",0)),"water":int(st.get("water",0)),"parts":int(st.get("parts",0)),"filter":int(st.get("filter",0)),"reliability":int(sim.state.get("reliability",0)),"unserved":int(sim.state.get("unserved",0)),"sick":int(sim.state.get("survival",{}).get("sick",0)),"deaths":int(sim.state.get("survival",{}).get("deaths",0))}

func _emit_surface_deltas() -> void:
 var now:=_surface_snapshot()
 if _last_surface_snapshot.is_empty():
  _last_surface_snapshot=now
  return
 for key in now:
  var delta:int=int(now[key])-int(_last_surface_snapshot.get(key,now[key]))
  if delta==0:continue
  var label:=str(key)+(" +" if delta>0 else " ")+str(delta)
  if feedback!=null:feedback.show_delta(label,delta>0,Vector2(1040,150))
 _last_surface_snapshot=now


var native_thread: Thread
var native_bridge = null
var native_request: Dictionary = {}

func _request_native_decision() -> void:
 if native_thread != null or ecology.running or sim.state.phase != "planning" or selected_id.is_empty():
  _notify("请在规划阶段选中居民，等待上一次建议完成。")
  return
 var pid: String = str(selected_id)
 var assignment: Dictionary = sim.effective_assignment(pid, board)
 if assignment.is_empty() or str(board.get("isolate", "")) == pid:
  _notify("当前居民没有可用的岗位建议。")
  return
 var candidates: Array = sim.decision_candidates(pid, assignment, board).duplicate(true)
 var observable: Dictionary = sim.observable_npc_state(pid, assignment, board, {"locked_target":false,"blocked":false}, {})
 var local_client = _make_client()
 native_bridge = preload("res://edge_ai_bridge.gd").new()
 native_bridge.client = local_client
 native_request = {"person_id":pid, "board":JSON.stringify(board), "observable":JSON.stringify(observable), "revision":int(sim.state.get("environment_revision",0)), "turn":int(sim.state.turn), "seed":int(sim.state.seed)}
 native_thread = Thread.new()
 var error := native_thread.start(Callable(native_bridge,"choose").bind(candidates, observable, int(sim.state.seed), pid))
 if error != OK:
  native_thread = null
  native_request = {}
  _notify("端侧建议启动失败；继续使用规则决策。")
  return
 _notify("正在本机计算居民建议；可以继续查看安排。")

func _poll_native_decision() -> void:
 if native_thread == null or native_thread.is_alive():return
 var result = native_thread.wait_to_finish()
 native_thread = null
 native_bridge = null
 var req := native_request
 native_request = {}
 if ecology.running or sim.state.phase != "planning" or int(sim.state.seed) != int(req.get("seed",-1)) or int(sim.state.turn) != int(req.get("turn",-1)) or int(sim.state.get("environment_revision",0)) != int(req.get("revision",-1)) or JSON.stringify(board) != str(req.get("board","")):
  _notify("安排或环境已变化；这次端侧建议已过期。")
  return
 var current_pid:=str(req.get("person_id",""))
 var current_assignment: Dictionary=sim.effective_assignment(current_pid,board)
 var current_observable: Dictionary=sim.observable_npc_state(current_pid,current_assignment,board,{"locked_target":false,"blocked":false},{})
 if JSON.stringify(current_observable)!=str(req.get("observable","")):
  _notify("居民状态已变化；这次端侧建议已过期。")
  return
 var applied: Dictionary = sim.apply_native_suggestion(current_pid, board, result if result is Dictionary else {})
 if bool(applied.get("ok",false)):
  _notify("端侧建议已通过规则复核：%s。开始本段后将按实际行动结算。" % str(applied.action_id))
 else:
  _notify("端侧建议不可用或已不合法；本段继续使用规则决策。")

var summary_thread: Thread
var summary_client = null
var summary_request: Dictionary = {}

func _request_summary_draft() -> void:
 if summary_thread != null or ecology.running or sim.state.phase != "review":
  _notify("请在段末报告页等待上一份草稿完成。")
  return
 var local_client = _make_client()
 if local_client == null or not local_client.can_generate():
  _notify("本地文本模型不可用；继续查看原始交接回执。")
  return
 var fb: Dictionary = sim.feedback_view()
 var facts: Dictionary = {"turn":int(sim.state.turn),"headline":str(fb.get("headline","")),"outputs":fb.get("outputs",{}),"stock_delta":fb.get("stock_delta",{})}
 var system := "你是交班记录员。仅使用给定登记事实，用一句简短中文概括；没有资料的事不要推断。"
 var user := JSON.stringify(facts)
 summary_request = {"turn":int(sim.state.turn),"seed":int(sim.state.seed),"facts":facts}
 summary_client = local_client
 summary_thread = Thread.new()
 var error := summary_thread.start(Callable(summary_client,"generate_params").bind(system,user,{"max_tokens":64,"temp":0.2,"seed":int(sim.state.seed)%2147483647}))
 if error != OK:
  summary_thread = null
  summary_client = null
  summary_request = {}
  _notify("交接草稿启动失败；原始回执仍可查看。")
  return
 _notify("正在本机整理交接草稿；原始回执仍可查看。")

func _poll_summary_draft() -> void:
 if summary_thread == null or summary_thread.is_alive():return
 var result = summary_thread.wait_to_finish()
 summary_thread = null
 summary_client = null
 var request := summary_request
 summary_request = {}
 if int(sim.state.seed) != int(request.get("seed",-1)) or int(sim.state.turn) != int(request.get("turn",-1)) or sim.state.phase != "review":return
 if not result is Dictionary or not bool(result.get("ok",false)):
  _notify("交接草稿生成失败；请以原始回执为准。")
  return
 var text := str(result.get("text","")).strip_edges().replace("[", "［").replace("]", "］")
 if text.is_empty() or text.length()>180:
  _notify("交接草稿无效；请以原始回执为准。")
  return
 var report := {"source":"本机模型 / 交接草稿", "kind":"handover_draft", "text":text, "people":[], "basis":"本段登记与岗位回执；模型生成", "limit":"自动草稿可能不准确；请核对原始回执。", "turn":int(sim.state.turn), "speaker_kind":"observer", "pair_id":""}
 sim.state.reports.append(report)
 if not sim.state.journal.is_empty():sim.state.journal[-1].reports=sim.state.reports.duplicate(true)
 _refresh_report_tab()
 _notify("交接草稿已加入本段报告，请核对原始回执。")

func _exit_tree() -> void:
 if summary_thread != null:
  summary_thread.wait_to_finish()
  summary_thread = null
  summary_client = null
 if native_thread != null:
  native_thread.wait_to_finish()
  native_thread = null

func _process(delta:float) -> void:
 _poll_native_decision()
 _poll_summary_draft()
 if not is_instance_valid(world) or ecology.actors.is_empty():return
 if modal==null and not test_mode:
  if ecology.running:ecology.advance(delta)
  elif sim.state.phase=="planning" and not replaying:ecology.idle(minf(delta,.05))
 world.sync_actors(delta)
 _update_resident_wheel()
 refresh_clock+=delta
 surface_clock+=delta
 if refresh_clock>.15:
  refresh_clock=0
  _refresh_activity()
  _refresh_console()
  if ecology.running:
   time_slider.set_value_no_signal(ecology.elapsed)
   time_label.text=_clock(ecology.elapsed)

  if surface_clock>.5:
   surface_clock=0
   _sync_drawer()
   _refresh_dock()
   _emit_surface_deltas()
func _clock(value:float) -> String:
 var minutes=int(clampf(value/ecology.duration,0,1)*120)
 return "%02d:%02d / 02:00" % [int(minutes/60),minutes%60]

## 鎶ュ憡璇︽儏锛氬苟鎺掓樉绀恒€岃鏀跨殑璇存硶 / 鍦ㄥ満鑰呯殑璇存硶銆嶃€?
## 鍏抽敭锛氫笉鍚堝苟銆佷笉瑁佸喅銆傜帺瀹剁湅鍒扮殑鏄袱绉嶈娉曪紝涓嶆槸琚暣鐞嗚繃鐨勩€屽瑙傜増鏈€嶃€?
func _report_view(rep: Dictionary) -> String:
 var lines: Array = []
 lines.append("[font_size=22]"+str(rep.get("source",""))+"[/font_size]")
 var speaker := str(rep.get("speaker_kind",""))
 var label_map: Dictionary = {"institution":_tr("ui.report.speaker.institution", "行政"),"resident":_tr("ui.report.speaker.resident", "在场者"),"observer":_tr("ui.report.speaker.observer", "值班记录")}
 var display: String = str(label_map.get(speaker, speaker))
 lines.append("[color=#7f9390]"+_tr("ui.report.speaker", "署名：")+"[/color][color=#d9b983]"+display+"[/color]")
 lines.append("")
 lines.append("[color=#d6ddd2]"+str(rep.get("text",""))+"[/color]")
 lines.append("")
 # 濡傛灉鏈夊搴旂殑鍙︿竴璇达紝骞舵帓鎽嗗嚭鏉?
 var pair_id := str(rep.get("pair_id",""))
 if pair_id != "" and voice != null and voice.has_pair(pair_id):
  var pr: Dictionary = voice.get_pair(pair_id)
  lines.append("[color=#3b565d]──────  "+_tr("ui.report.alternate", "同一件事的另一种说法")+"  ──────[/color]")
  lines.append("")
  lines.append("[color=#7f9390]"+str(pr.fact)+"[/color]")
  lines.append("")
  lines.append("[color=#d9b983]"+str(pr.institution.get("term",""))+"[/color]  [color=#7f9390]琛屾斂[/color]")
  lines.append("[color=#c8bfa8]"+str(pr.institution.get("line",""))+"[/color]")
  lines.append("")
  lines.append("[color=#a4c6a8]"+str(pr.lived.get("term",""))+"[/color]  [color=#7f9390]鍦ㄥ満鑰匸/color]")
  lines.append("[color=#d6ddd2]"+str(pr.lived.get("line",""))+"[/color]")
  lines.append("")
  lines.append("[i][color=#7f9390]"+str(pr.note)+"[/color][/i]")
  lines.append("")
 lines.append("[color=#7f9390]"+_tr("ui.report.basis", "依据：")+str(rep.get("basis",""))+"[/color]")
 lines.append("[color=#7f9390]"+_tr("ui.report.limit", "这句话没有覆盖：")+str(rep.get("limit",""))+"[/color]")
 return "\n".join(lines)

## 鎶ュ憡椤碉細鍐呭祵鍦ㄤ富鐣岄潰绗笁椤碉紝涓嶅啀鏄脊绐椼€?
func _build_report_tab(parent:Node) -> void:
 var head=HBoxContainer.new();parent.add_child(head)
 head.add_child(_label("同一件事的多种说法",14,C.accent))
 _space(head)
 var sources_button:=_button("鍏ㄩ儴鏉ユ簮",_show_reports)
 sources_button.set_meta("tutorial_id","核对材料来源")
 head.add_child(sources_button)
 var draft_button=_button("鐢熸垚浜ゆ帴鑽夌",_request_summary_draft)
 draft_button.tooltip_text="使用本机文本模型，根据本段登记与岗位回执生成草稿。"
 head.add_child(draft_button)
 field_report_bar=HBoxContainer.new();parent.add_child(field_report_bar)
 field_report_label=_wrap("",14,C.accent);field_report_bar.add_child(field_report_label)
 field_register_button=_button("打开物资账 →",_show_inventory);field_report_bar.add_child(field_register_button)
 var split=HSplitContainer.new();split.size_flags_vertical=SIZE_EXPAND_FILL;split.split_offset=300;parent.add_child(split)
 var left=VBoxContainer.new();left.custom_minimum_size.x=280;split.add_child(left)
 report_list=ItemList.new();report_list.set_meta("tutorial_id","本段报告");report_list.size_flags_vertical=SIZE_EXPAND_FILL;left.add_child(report_list)
 var right=VBoxContainer.new();split.add_child(right)
 report_detail=_rich();report_detail.size_flags_vertical=SIZE_EXPAND_FILL;right.add_child(report_detail)
 report_list.item_selected.connect(func(i):
  var reports:Array=sim.state.get("reports",[])
  if i>=0 and i<reports.size():
   report_detail.text=_report_view(reports[i])
   guide.accept("review_feedback")
   if tutorial_mode and _tutorial_step_event()=="inspect_report":guide.accept("inspect_report")
  )
var report_list:ItemList
var field_report_bar:HBoxContainer
var field_report_label:Label
var field_register_button:Button
var report_detail:RichTextLabel
var main_tabs:TabContainer
## 涓栫晫绯荤粺鐘舵€佹潯锛堟秾鐜?/ 绀句氦 / 缁忔祹锛?
var sys_strip:HBoxContainer
var sys_event_label:Label
var sys_social_label:Label
var sys_econ_label:Label
var sys_grade_label:Label
## 浜嬩欢椤电
var event_list:ItemList
var event_confirm_button:Button
var event_detail:RichTextLabel
var event_response_box:VBoxContainer
var event_free_input:LineEdit
var event_selected_id:String=""

## 鍒锋柊鎶ュ憡椤?
func _refresh_report_tab() -> void:
 if report_list==null:return
 var receipt_text:=_field_receipt_text()
 var show_receipt:bool=receipt_text!="" and sim.state.phase=="review"
 field_report_bar.visible=show_receipt
 field_report_label.text="鎼滄煡鍥炴墽 路 "+receipt_text
 field_register_button.visible=show_receipt and receipt_text.contains("灏氭湭鐧昏")
 report_list.clear()
 var reports:Array=sim.state.get("reports",[])
 for r in reports:
  report_list.add_item(str(r.get("source",""))+"  /  "+str(r.get("speaker_kind","")))
 if report_detail!=null:
  report_detail.text="[color=#7f9390]閫変竴鏉＄湅涓や晶璇存硶銆俒/color]"

func _goto_tab(name:String) -> void:
 if tutorial_mode and guide.current_tab()!=name:return
 if main_tabs==null:return
 for i in range(main_tabs.get_tab_count()):
  if main_tabs.get_tab_title(i)==name:
   main_tabs.current_tab=i
   return

func _refresh_all() -> void:
 _sync_drawer()
 var idx=int(sim.state.turn) if sim.state.phase=="planning" else maxi(0,int(sim.state.turn)-1)
 # 鍚屼竴涓姸鎬佸湪涓嶅悓浜哄槾閲屼笉涓€鏍凤細琛屾斂璇淬€岃鍔ㄤ腑銆嶏紝鍦ㄥ満鑰呰銆屽湪骞层€嶃€?
 # 杩欓噷鏄剧ず涓ょ锛屼笉閫変竴涓綋瀹樻柟鐗堟湰銆?
 var ph := "running" if ecology.running else ("planning" if sim.state.phase=="planning" else "review")
 var ph_inst: String = voice.phase_label(ph,"institution") if voice!=null else ph
 var ph_lived: String = voice.phase_label(ph,"resident") if voice!=null else ph
 phase_label.text=_tr("ui.shift.phase_line", "%s ｜ 第%d班 · %d/3段") % [_tr("ui.shift.phase."+ph,ph),mini(3,int(idx/3)+1),idx%3+1]
 phase_label.tooltip_text=ph_inst+" 路 "+ph_lived
 var stock:Dictionary=sim.state.recorded_stock
 # 涓绘祦绋嬫樉绀虹櫥璁伴噺锛涘疄闄呴噺鍙兘鏇村皯锛堣棌鍖?鏈櫥璁板彇鐢級锛屽樊棰濇湰韬槸淇℃伅
 var line := "记录库存：食物 %d · 清水 %d · 零件 %d" % [int(stock.get("food",0)),int(stock.get("water",0)),int(stock.get("parts",0))]
 if survival != null:
  var visible: Dictionary = survival.stocks_visible()
  line = "已登记：加工食品%d 零件%d 滤材%d 工具%d · 实际数量待核实" % [int(visible.get("processed_food",0)),int(visible.get("parts",0)),int(visible.get("filter",0)),int(visible.get("tool",0))]
  var dead := 0
  var sick := 0
  for p in sim.state.residents:
   if bool(p.get("dead", false)):
    dead += 1
   elif bool(p.get("sick", false)):
    sick += 1
  if dead > 0 or sick > 0:
   line += " · 病弱 %d · 死亡 %d" % [sick, dead]
 var env_summary:Dictionary=sim.environment_public_summary()
 var env_notice:="设备 %d%% · 污染 %d" % [int(env_summary.reliability),int(env_summary.pollution)]
 if bool(env_summary.facility_fault):env_notice+=" · 设施故障"
 var access_notice:=sim.latest_public_environment_notice()
 if access_notice!="":env_notice+=" · "+access_notice
 var public_updates:Array=sim.public_goal_updates()
 if not public_updates.is_empty():
  var latest:Dictionary=public_updates[-1]
  var resident_name:=str(sim.resident(str(latest.resident_id)).get("name","居民"))
  env_notice+=" · %s：%s" % [resident_name,str(latest.new_public_goal)]
 var brief:Dictionary=sim.resource_brief()
 var pressure_notice:="本段最低需求 饭%d/水%d · 结算后余量 饭%+d/水%+d · %s" % [int(brief.get("food_need",0)),int(brief.get("water_need",0)),int(brief.get("food_after_need",0)),int(brief.get("water_after_need",0)),str(brief.get("forecast_band","瀹夊叏"))]
 resource_label.text=(_tr("ui.resource.summary", "登记 饭 %d / 水 %d  ·  需求 %d 人  ·  预计 饭 %d / 水 %d 段") % [int(brief.get("food",0)),int(brief.get("water",0)),int(brief.get("population",0)),int(brief.get("food_runway",0)),int(brief.get("water_runway",0))]) if int(brief.get("food_runway",0))<=1 or int(brief.get("water_runway",0))<=1 else ""
 resource_label.visible=not resource_label.text.is_empty()
 resource_label.tooltip_text=line+"\n"+pressure_notice+"\n"+env_notice
 var pending_field:Dictionary=board.get("field_search",{})
 field_button.text=_tr("ui.scene.search_scheduled","鎼滄煡路宸叉帓") if not pending_field.is_empty() and sim.state.phase=="planning" else _tr("ui.scene.search","琛ョ粰鎼滄煡")
 field_button.disabled=ecology.running
 begin_button.disabled=ecology.running or sim.state.phase!="planning" or sim.state.finished
 next_button.disabled=ecology.running or sim.state.phase=="planning"
 next_button.text=_tr("ui.shift.ending", "查看终局 →") if sim.state.finished else _tr("ui.shift.next", "进入下一段 →")
 # 娈电粨鏉燂細鑷姩鍒囧埌鎶ュ憡椤碉紝涓嶇敤鍐嶆壘寮圭獥锛涘悓鏃跺埛鏂板垪琛?
 _refresh_report_tab()
 if sim.state.phase=="review" and not sim.state.finished:
  next_button.text=_tr("ui.shift.next_review", "读完报告 · 进入下一段 →")
 elif sim.state.finished:
  next_button.text=_tr("ui.shift.ending", "查看终局 →")
 task_select.disabled=ecology.running or sim.state.phase!="planning"
 approach_select.disabled=task_select.disabled
 time_slider.editable=not ecology.running and not ecology.frames.is_empty()
 _refresh_selection()
 _refresh_activity()
 _refresh_guide()
 _refresh_systems_strip()
 _refresh_events_tab()
 _refresh_console()


## 绯荤粺鐘舵€佹潯锛氭秾鐜?/ 绀句氦 / 缁忔祹涓夋潯閾捐矾鐨勫疄鏃惰鏁般€?
## 鍏ㄩ儴鍙栬嚜 sim.systems_summary()锛屾病鏈夊崰浣嶆暟瀛椼€?
 _refresh_dock()
func _refresh_systems_strip() -> void:
 if sys_event_label==null:
  return
 var s:Dictionary=sim.systems_summary()
 if s.is_empty():
  # 绗竴娈佃繕娌¤窇锛氫笉鏄剧ず绌哄瓧绗︿覆锛岀敤鐪熷疄搴撳瓨鍏堢粰鍑恒€岃兘鎾戝嚑娈点€嶃€?
  # 杩欐牱鐘舵€佹潯浠庡紑灞€璧峰氨鏈変俊鎭紝鑰屼笉鏄竴鐗囩┖鐧姐€?
  var brief:Dictionary=sim.resource_brief()
  sys_event_label.text=_tr("ui.system.events","事件 %d 件 · 最高严重度 %.0f%%") % [0,0.0]
  sys_social_label.text=_tr("ui.system.social","表达 %d · 传闻 %d · 舆情 %d") % [0,0,0]
  sys_econ_label.text=_tr("ui.system.runway","登记估算：饭 %d 段 · 水 %d 段") % [int(brief.get("food_runway",0)),int(brief.get("water_runway",0))]
  sys_grade_label.text=""
  return
 var pending:=int(s.get("pending_events",0))
 var sev:=float(s.get("severity_max",0.0))
 sys_event_label.text=_tr("ui.system.events","事件 %d 件 · 最高严重度 %.0f%%") % [pending,sev*100.0]
 sys_social_label.text=_tr("ui.system.social","表达 %d · 传闻 %d · 舆情 %d") % [int(s.get("sayings",0)),int(s.get("rumors",0)),int(s.get("opinion",0))]
 var brief:Dictionary=sim.resource_brief()
 sys_econ_label.text=_tr("ui.system.runway","登记估算：饭 %d 段 · 水 %d 段") % [int(brief.get("food_runway",0)),int(brief.get("water_runway",0))]
 sys_grade_label.text=""

## 鎺掔彮棰勮锛氭妸姣忎釜浜虹殑鎶€鑳姐€佸尮閰嶅垎銆佹潈閲嶆媶瑙ｆ樉绀哄嚭鏉ャ€?
## 鐜╁鑳界湅瑙併€屼负浠€涔堟槸浠栥€嶏紝鑰屼笉鏄竴涓粦绠便€?
func _schedule_preview_text() -> String:
 if sim == null or sim.state.get("residents", []).is_empty():
  return "（还没有名单）"
 var DIR = preload("res://role_director.gd")
 var SK = preload("res://skill_system.gd")
 var dir = DIR.new()
 var capacity := {"ration": 2, "water": 2, "maintenance": 2, "archive": 2, "care": 2, "liaison": 1}
 var sched: Dictionary = dir.schedule(sim.state.residents, capacity, float(sim.state.get("hour", 0.0)))
 var lines: Array = []
 lines.append("[color=#a4c6a8]鏈鎺掔彮棰勮[/color]")
 lines.append("[color=#7f9390]鍖归厤鍒?= 鎶€鑳矫?.42 + 鐩爣脳0.20 + 鐤插姵脳0.18 + 鎰忔効脳0.12 + 閲嶅脳0.08[/color]")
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
  lines.append("[b]%s[/b] -> [color=#d9b983]%s[/color]  [color=#7f9390]%.2f[/color]" % [
   str(p.name), _skill_name(task), float(entry.score)])
  lines.append("   %s %s · 熟练 %.0f（%s）" % [_mini_bar(prof), str(lv.name), prof, str(lv.note)])
  lines.append("   [color=#7f9390]技能 %.2f · 目标 %.2f · 疲劳 %.2f · 意愿 %.2f · 重复 %.2f[/color]" % [
   float(d.get("skill",0)), float(d.get("goal",0)), float(d.get("fatigue",0)),
   float(d.get("will",0)), float(d.get("repeat",0))])
  if str(d.get("goal_note", "")) != "":
   lines.append("   [color=#a4c6a8]推进目标：%s[/color]" % str(d.goal_note))
  lines.append("")
 return "\n".join(lines)





## 绮剧鍒嗘瀽锛氬彸渚т晶杈规爮瑙傚療锛堜笉鏄ā鎬佲€斺€斿満鏅笌鍥捐氨鍚屽睆锛岃瀵熸槸"杈圭湅杈圭寽"锛?
var psyche_side:Control
var psyche_frame:Control
var psyche_panel

func _build_psyche_side() -> void:
 # 瑙傚療渚ф爮锛氶敋瀹氬彸渚х殑娴姩婊氬姩鍒椻€斺€斾笉鎸ゅ崰涓诲尯鏈€灏忓搴︼紝鍦烘櫙涓庡浘璋卞悓灞忓鐓?
 # PanelContainer 缁欐暣鏍忓疄搴曪紝婊氬姩鏉″尯鍩熶笉浼氶€忓嚭搴曚笅鐨勫満鏅寜閽?
 var frame=PanelContainer.new()
 frame.anchor_left=1.0
 frame.anchor_right=1.0
 frame.anchor_top=0.0
 frame.anchor_bottom=1.0
 frame.grow_horizontal=Control.GROW_DIRECTION_BEGIN
 frame.grow_vertical=Control.GROW_DIRECTION_BOTH
 frame.offset_left=-456.0
 frame.offset_right=-10.0
 frame.offset_top=170.0
 frame.offset_bottom=-110.0
 frame.visible=false
 add_child(frame)
 var sc=ScrollContainer.new()
 sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 frame.add_child(sc)
 psyche_side=sc
 psyche_frame=frame

func _show_psyche() -> void:
 if is_instance_valid(psyche_panel):
  _close_psyche_side()
  return
 _close_modal()
 var roster=sim.state.get("residents",[])
 # 鍒濆鍖?collapse 鐘舵€?
 var cs=preload("res://collapse_system.gd")
 for p in roster: cs.init_person(p)
 var panel=preload("res://psyche_panel.gd").new()
 panel.sidebar_mode=true
 panel.setup(roster,sim.state)
 panel.custom_minimum_size=Vector2(438,0)
 panel.closed.connect(_close_psyche_side)
 # 鍥捐氨鐐瑰嚮銆岃繖涓€娈电殑鍘诲悜銆嶁啋 鎶婂満鏅Щ鍒拌瑙掕壊鏈€鍚庡湪鐨勪綅缃紱渚ф爮淇濇寔鎵撳紑锛屼袱杈瑰悓灞忓鐓?
 panel.request_focus_zone.connect(func(z:int):
  world.follow_actor=false
  world.focus_zone(z))
 psyche_side.add_child(panel)
 psyche_panel=panel
 psyche_frame.visible=true
 # 瑙傚療鏃舵暟鎹爮璁╀綅锛氫竴灞忓彧寮€涓€涓晶鏍忥紝1600px 瀹芥墠瑁呭緱涓嬪満鏅?鍥捐氨
 if data_dock!=null:
  data_dock.visible=false
 if selected_id!="":
  panel.select_by_id(str(selected_id))

func _close_psyche_side() -> void:
 if is_instance_valid(psyche_panel):
  psyche_panel.queue_free()
 psyche_panel=null
 if psyche_side!=null:
  psyche_frame.visible=false
 if data_dock!=null:
  data_dock.visible=true

## 鍗忎綔闈㈡澘
func _show_cooperation() -> void:
 _close_modal()
 var col=_modal("鍗忎綔")
 var panel=preload("res://cooperation_panel.gd").new()
 panel.setup(sim.state.get("residents",[]))
 panel.custom_minimum_size=Vector2(1020,640)
 panel.closed.connect(_close_modal)
 col.add_child(panel)

## 澶栭儴鍖哄煙闈㈡澘
func _show_external() -> void:
 _close_modal()
 var col=_modal("澶栭潰")
 var panel=preload("res://external_panel.gd").new()
 panel.setup(int(sim.state.get("seed",0)))
 panel.custom_minimum_size=Vector2(1000,620)
 panel.closed.connect(_close_modal)
 panel.returned.connect(func(r):
  var n:=0
  for p in r.get("picked",[]):
   n+=int(p.amount)-int(p.get("lost",0))
  _notify("从%s回来：带回 %d 件" % [str(r.get("zone","")), n])
  _refresh_all())
 col.add_child(panel)

func _field_receipt_text() -> String:
 var receipt:Dictionary=sim.state.get("field_receipt",{})
 if receipt.is_empty():return ""
 var text:=str(receipt.text)
 var stack:Dictionary=survival.resource.stack_by_id(str(receipt.get("stack_id",""))) if survival!=null else {}
 if stack.is_empty():return text
 if bool(stack.get("registered",false)):return text.replace("尚未登记","已登记")
 if str(stack.state)!="in_place":return text.replace("灏氭湭鐧昏","璇ュ爢宸蹭笉鍦ㄥ簱")
 return text

## 鎼滄煡鍙畨鎺掞紝涓嶅湪浜や簰闈㈡澘閲岀洿鎺ュ彇璧颁笢瑗裤€?
func _show_collection() -> void:
 if tutorial_mode:
  _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))
  return
 if ecology.running:
  _notify("本段正在执行。可在现场看行程，段末再改安排。")
  return
 var col=_modal("补给搜查 / 后勤区后备物资")
 modal.set_meta("pause_tutorial_overlay",true)
 if is_instance_valid(tutorial_overlay):tutorial_overlay.visible=false
 col.add_child(_wrap("查找 → 送交 → 登记。每段限派一人，替代其本段原岗位；尚未搜查的物资种类和数量未知。",15,C.text))
 var previous:=_field_receipt_text()
 if previous!="":col.add_child(_wrap("鏈€杩戝洖鎵?路 "+previous,14,C.accent))
 if sim.state.phase!="planning" or sim.state.finished:
  col.add_child(_wrap("本段已结束。先核对回执，下一段再安排搜查。"))
  return
 var sites:Array=sim.field_search_rows()
 var people:Array=[]
 for p in sim.state.residents:
  if not bool(p.get("dead",false)) and str(p.id)!=str(board.get("isolate","")):people.append(p)
 if sites.is_empty() or people.is_empty():
  col.add_child(_wrap("当前没有可派遣人员或公开补给点。"));return
 var pending:Dictionary=board.get("field_search",{})
 var site:=_option([],Callable());site.name="FieldSite"
 for i in range(sites.size()):
  var row:Dictionary=sites[i]
  var access_label := "需要授权" if row.access == "permission" else "公共区域"
  site.add_item("%s · %s · %s" % [row.label, access_label, "已回收" if row.recovered else ("门禁受限" if row.locked else "未搜索")])
  if row.id==pending.get("point_id", ""):site.select(i)
 col.add_child(_label("01 搜查地点",13,C.accent));col.add_child(site)
 var person:=_option([],Callable());person.name="FieldResident"
 for i in range(people.size()):
  var p:Dictionary=people[i]
  person.add_item("%s · 疲劳 %d" % [p.name,p.fatigue])
  if p.id==pending.get("resident_id", selected_id):person.select(i)
 col.add_child(_label("02  娲鹃仯居民",13,C.accent));col.add_child(person)
 var status:=_wrap("",15,C.text);status.name="FieldRouteStatus";col.add_child(status)
 var action_row:=HBoxContainer.new();col.add_child(action_row)
 var submit:=_button("安排搜查并查看路线",func():
  var row:Dictionary=sites[site.selected]
  var p:Dictionary=people[person.selected]
  board["field_search"]={"point_id":str(row.id),"resident_id":str(p.id)}
  _close_modal();_select_person(str(p.id),false)
  var route:Dictionary=SIM.FIELD.route(_pcg_habitat,sim.field_search_spec(board),ecology.actors[p.id].position)
  if route.reason=="":world.focus_field_route(route.outbound,route.inbound,int(row.floor))
  _goto_tab("场景");_preview()
  _refresh_all()
  _notify("已安排%s搜查%s，替代原岗位。绿线去搜查，琥珀线送交；开始本段后才出发。" % [p.name,row.label]))
 submit.name="FieldQueue";action_row.add_child(submit)
 if not pending.is_empty():
  action_row.add_child(_button("鎾ら攢鏈鎼滄煡",func():
   board.erase("field_search");_close_modal();_refresh_all();_preview();_notify("已撤销搜查，恢复原岗位。")))
 var evaluate=func():
  var row:Dictionary=sites[site.selected]
  var p:Dictionary=people[person.selected]
  var prior:Dictionary=board.assignments[p.id]
  var draft:Dictionary={"field_search":{"point_id":row.id,"resident_id":p.id}}
  var route:Dictionary=SIM.FIELD.route(_pcg_habitat,sim.field_search_spec(draft),ecology.actors[p.id].position)
  submit.disabled=not str(route.reason).is_empty()
  var estimate:float=(float(route.get("distance_m",0.0))/ecology.WALK_SPEED_M_PER_SECOND + float(row.hours)*ecology.SEARCH_SECONDS_PER_HOUR)/ecology.duration
  var route_note:="往返路线约 %.0f 米，不含排队；预计占本段 %d%%。%s" % [float(route.get("distance_m",0.0)),ceili(estimate*100.0),"剩余时间较少，建议改派就近居民。" if estimate>=0.75 else "仍有时间在本段结束前完成交接。"]
  var response:String=sim.field_response_preview(str(p.id),board)
  status.text="替代「%s」 · 现场搜查 %d 工时，另计行程。\n%s\n规则预估：%s；非本人承诺。" % [SIM.TASKS[prior.task].label,row.hours,
   "已回收" if row.recovered else (SIM.FIELD.receipt_text(str(route.reason))+"。" if submit.disabled else route_note),response]
 site.item_selected.connect(func(_index):evaluate.call())
 person.item_selected.connect(func(_index):evaluate.call())
 evaluate.call()

## 搴撳瓨闈㈡澘
func _show_inventory() -> void:
 if not _tutorial_action_allowed(["resources"]):return
 if tutorial_mode:
  for frame in tool_windows.duplicate():
   if is_instance_valid(frame) and str(frame.get_meta("tool_id",""))=="inventory_tool":_close_tool_window(frame)
 _close_modal()
 var col=_modal("搴撳瓨")
 var panel=preload("res://inventory_panel.gd").new()
 panel.setup(survival.resource if survival!=null else null, sim.state.get("manifest",{}), not ecology.running and not tutorial_mode)
 panel.set_meta("tutorial_id","物资账")
 panel.custom_minimum_size=Vector2(1000,620)
 panel.closed.connect(func():
  _close_modal()
  if tutorial_mode and _tutorial_step_event()=="resources":guide.accept("resources"))
 panel.registered.connect(func(r):
  _notify("登记 %d 堆 / %d 件" % [int(r.get("registered_stacks",0)),int(r.get("registered_units",0))])
  _refresh_all())
 col.add_child(panel)

func _show_room_access() -> void:
 if not _tutorial_action_allowed(["inspect_facilities"]):return
 _close_modal()
 var col=_modal("设施权限 / 门禁")
 if tutorial_mode and _tutorial_step_event()=="inspect_facilities":
  guide.set_target_override("设施确认")
 var rooms:Array=[]
 if _pcg_habitat!=null:
  var seen:Dictionary={} 
  for door in _pcg_habitat.manifest.get("doors",[]):
   var rid:=str(door.get("room_id",""))
   if rid=="" or seen.has(rid):continue
   seen[rid]=true
   var room:Dictionary=_pcg_habitat._room_virtual(rid)
   if not room.is_empty():rooms.append(room)
 if rooms.is_empty():
  col.add_child(_wrap("当前建筑没有可操作门口。",14))
  col.add_child(_button("关闭",_close_modal))
  return
 var pick:=OptionButton.new()
 pick.set_meta("tutorial_id","设施房间");pick.set_meta("tutorial_selected",true)
  # 
 
 for room in rooms:
  pick.add_item("%s · %s" % [str(room.get("label",room.get("id",""))),str(room.get("archetype",""))])
 col.add_child(pick)
 var status:=_wrap("选择房间查看当前权限。",14)
 col.add_child(status)
 var confirm_access: Button
 var refresh_status=func():
  var room:Dictionary=rooms[clampi(pick.selected,0,rooms.size()-1)]
  var rid:=str(room.get("id",""))
  status.text="房间：%s\n权限：%s\n门禁限制会阻断居民进出路径；室内已有居民仍可活动。" % [str(room.get("label",rid)),"限制中" if _pcg_habitat.is_room_locked(rid) else "开放"]
 pick.item_selected.connect(func(_i):
  
  if is_instance_valid(confirm_access):confirm_access.disabled=false
  refresh_status.call()
  if tutorial_mode and _tutorial_step_event()=="inspect_facilities":
   var selected_room:Dictionary=rooms[clampi(pick.selected,0,rooms.size()-1)]
   var selected_id:=str(selected_room.get("id",""))
   var access_state:=_tr("tutorial.facilities.locked", "限制中") if _pcg_habitat.is_room_locked(selected_id) else _tr("tutorial.facilities.open", "开放")
   guide.set_target_override("设施确认")
   _notify(_tr("tutorial.facilities.reviewed", "已查看 %s：门禁%s。门禁影响通路，不代表在场者的意愿。") % [str(selected_room.get("label",selected_id)),access_state])
 )
 refresh_status.call()
 
  
 var toggle:=_button("切换门禁",_toggle_room_access.bind(rooms,pick,refresh_status))
 toggle.disabled=tutorial_mode
 col.add_child(toggle)
 if tutorial_mode:
  confirm_access=_button(_tr("tutorial.facilities.confirm","已查看门禁，继续 →"),func():
   guide.accept("inspect_facilities")
   for frame in tool_windows.duplicate():
    if is_instance_valid(frame) and str(frame.get_meta("tool_id","")) in ["management_tool","toolbox"]:_close_tool_window(frame)
   _close_modal())
  confirm_access.disabled=not bool(pick.get_meta("tutorial_selected",false))
  confirm_access.set_meta("tutorial_id","设施确认")
  col.add_child(confirm_access)
 col.add_child(_button("关闭",_close_modal))

 if tutorial_mode and col.get_child_count()>0:
  col.get_child(col.get_child_count()-1).visible=false

func _toggle_room_access(rooms:Array,pick:OptionButton,refresh_status:Callable) -> void:
 if tutorial_mode:
  _notify(_tr("tutorial.action_blocked", "此设施检查为只读；教学结束后可在正式剧本中修改门禁。"))
  return
 if ecology.running or sim.state.phase!="planning":
  _notify("门禁只能在规划阶段变更；本段执行中不接受权限改动。")
  return
 var room:Dictionary=rooms[clampi(pick.selected,0,rooms.size()-1)]
 var rid:=str(room.get("id",""))
 var locked:bool=not _pcg_habitat.is_room_locked(rid)
 var result:Dictionary=sim.set_room_access(rid,locked,"operator")
 if not bool(result.get("ok",false)):
  _notify("门禁变更失败："+str(result.get("reason","未知原因")));return
 _pcg_habitat.set_room_locked(rid,locked)
 _sync_room_access()
 sim._add_report("门禁变更 / " + str(room.get("label",rid)),"restriction","设施门禁已%s；环境版本 %d，运行中的行动会重新核对路径。" % ["限制" if locked else "开放",int(sim.state.get("environment_revision",0))],[],"权限操作记录","门禁改变通行机会，不代表房间内人员的意愿或状态。",rid)
 refresh_status.call()
 if world!=null:world.refresh(sim.state)
 _refresh_all()

func _sync_room_access() -> void:
 if survival==null or survival.resource==null:return
 survival.resource.set_blocked_rooms(sim.state.get("locked_rooms",{}))

func _apply_room_locks() -> void:
 if _pcg_habitat==null:return
 for rid in sim.state.get("locked_rooms",{}):
  _pcg_habitat.set_room_locked(str(rid),true)
 _sync_room_access()

func _show_schedule_preview() -> void:
 _close_modal()
 var col=_modal("排班预览 / 为什么是他")
 var rt=_rich();col.add_child(rt)
 rt.text=_schedule_preview_text()
 rt.custom_minimum_size=Vector2(760,600)
 col.add_child(_button("关闭",_close_modal))

func _skill_name(id:String) -> String:
 var names={"ration":"分饭","water":"看水","maintenance":"修东西","archive":"记本子","care":"照看人","liaison":"跟外面说"}
 return str(names.get(id,id))

func _mini_bar(v:float) -> String:
 var filled=int(round(clampf(v/100.0,0.0,1.0)*8.0))
 return "["+"#".repeat(filled)+"-".repeat(8-filled)+"]"

func _select_first_person() -> void:
 # 涓嶅亣璁惧悕鍗曢噷鏈夎皝锛氬彇褰撳墠 roster 鐨勭涓€浜猴紱鍚嶅崟涓虹┖鍒欎粈涔堥兘涓嶉€夈€?
 if sim == null or sim.state.get("residents", []).is_empty():
  selected_id = ""
  return
 _select_person(str(sim.state.residents[0].id), false)

func _select_person(id:String,user_action:bool=true) -> void:
 if user_action and not _tutorial_action_allowed(["select_person", "ack_open_plan"]):return
 if not ecology.actors.has(id):return
 selected_id=id;world.set_selected(id)
 _refresh_selection()
 _preview()
 if is_instance_valid(psyche_panel):psyche_panel.select_by_id(str(id))
 for window in tool_windows:
  if is_instance_valid(window) and str(window.get_meta("tool_id",""))=="resident_inspector" and str(window.get_meta("resident_id",""))!=id:
   _show_resident_inspector()
   break
 if user_action:guide.accept("select_person")

func _refresh_selection() -> void:
 var p:Dictionary=sim.visible_profile(selected_id)
 if p.is_empty():return
 person_name.text=p.name
 person_role.text=p.role
 fatigue.value=int(p.fatigue)
 needs.text="%d / 100" % int(p.fatigue)
 var fragments=""
 for text in p.history:fragments+="鈥?"+str(text)+"\n"
 # 鎶€鑳戒笌鐩爣锛氬彲绉疮銆佸彲瑙佽繘搴︺€傜簿绁炰笌琛屼负鎻忚堪榛樿涓嶅嚭鐜般€?
 var skill_block = ""
 if p.has("skills_detail"):
  var SK = preload("res://skill_system.gd")
  var rows: Array = SK.profile(p.skills_detail)
  var shown := 0
  for row in rows:
   if shown >= 3:
    break
   var gpath: Dictionary = SK.growth_path(float(row.proficiency))
   var bar := _mini_bar(float(row.proficiency))
   skill_block += "  %s %s %s  %s\n" % [_skill_name(str(row.id)), bar, str(row.level_name), ("已满级" if bool(gpath.at_max) else "距离%s还差%.0f" % [str(gpath.next_name), float(gpath.remaining)])]
   shown += 1
 var goal_block = ""
 if p.has("goals"):
  for g in p.goals:
   var mark := "✓" if bool(g.get("done", false)) else "·"
   goal_block += "  %s %s：%.0f / %.0f\n" % [mark, str(g.label), float(g.get("progress", 0)), float(g.target)]
 person_copy.text="[color=#a4c6a8]本人表达[/color]\n"+str(p.history[0])+"\n\n[color=#d9b983]边界[/color]\n"+str(p.boundary)+"\n\n[color=#a4c6a8]手上有哪几样活[/color]\n"+(skill_block if skill_block!="" else "  （还没有记录）")+"\n[color=#d9b983]他自己想要的[/color]\n"+(goal_block if goal_block!="" else "  （还没说过）")+"\n待满足供给记录："+str(p.unmet)+"\n\n已知片段\n"+fragments
 var public_tendency:=str(p.get("goal_public",""))
 if public_tendency!="":person_copy.text+="\n\n[color=#a4c6a8]当前行动倾向 · 值班推测[/color]\n"+public_tendency+"；并非本人陈述。"
 var a:Dictionary=board.assignments[selected_id]
 task_select.select(maxi(0,SIM.TASK_ORDER.find(str(a.task))))
 approach_select.select(maxi(0,SIM.APPROACHES.find(str(a.approach))))
 for id in resident_rows:
  var row:Dictionary=resident_rows[id]
  if is_instance_valid(row.get("portrait")):row.portrait.set_selected(id==selected_id)
  if is_instance_valid(row.get("action")) and ecology.actors.has(id):
   row.action.text=str((ecology.actors[id] as Dictionary).get("label",""))
  if is_instance_valid(row.get("button")):
   row.button.add_theme_stylebox_override("normal",_style(Color("304941") if id==selected_id else C.inner,C.accent if id==selected_id else C.line,4))
 for id in roster:
  var color=C.accent if id==selected_id else C.line
  roster[id].add_theme_stylebox_override("normal",_style(Color("2c4038") if id==selected_id else C.inner,color,4))

func _refresh_activity() -> void:
 if not ecology.actors.has(selected_id):return
 activity.text=str(ecology.actors[selected_id].label)+("\n回看中 / 不改变当前世界" if replaying else "")
 for id in resident_rows:
  if ecology.actors.has(id) and is_instance_valid(resident_rows[id].get("action")):
   resident_rows[id].action.text=str((ecology.actors[id] as Dictionary).get("label",""))
 for id in roster:
  var a:Dictionary=ecology.actors[id]
  roster[id].text=sim.resident(id).name+"\n"+str(a.label).left(12)
 pause_button.text=_tr("ui.shift.resume", "▶ 继续") if ecology.paused else _tr("ui.shift.pause", "Ⅱ 暂停")

func _policy_changed(key:String,values:Array,index:int) -> void:
 if ecology.running or sim.state.phase!="planning":return
 if key=="route":_change_route(index)
 else:board[key]=values[index]

func _change_route(index:int) -> void:
 if ecology.running or sim.state.phase!="planning":return
 var selected_route:=str(SIM.ROUTES[clampi(index,0,SIM.ROUTES.size()-1)])
 if tutorial_mode and _tutorial_step_event()=="route":
  board.route=selected_route
  if selected_route!="staggered":
   _notify(_tr("tutorial.route.safe_required", "统一窗口会让部分居民无法领取。请选择错峰窗口，再开始教学段。"))
   return
  guide.accept("route")
  _close_modal()
  _notify("已选择错峰窗口。居民会按各自的可达时间领取。")
  return
 if not _tutorial_action_allowed(["route", "ack_open_plan"]):return
 board.route=selected_route
 var guide_route_step:bool=guide.enabled and not guide.completed and _tutorial_step_event()=="route"
 if guide.accept("route") and guide_route_step:_close_modal()
 _notify("领取窗口已改为："+SIM.ROUTE_LABELS[clampi(index,0,SIM.ROUTE_LABELS.size()-1)]+"。它会改变实际可达性与时间代价。")

func _change_task(index:int) -> void:
 if ecology.running or sim.state.phase!="planning":return
 if not _tutorial_action_allowed(["assign", "ack_open_plan"]):return
 var next_task:=str(SIM.TASK_ORDER[index])
 var previous_task:=str(board.assignments[selected_id].task)
 board.assignments[selected_id].task=next_task
 if previous_task!=next_task:_tutorial_assignment_changed(str(selected_id))
 _refresh_selection();_preview()
 if tutorial_mode and _tutorial_step_event()=="resources":
  for frame in tool_windows.duplicate():
   if is_instance_valid(frame) and str(frame.get_meta("tool_id",""))=="resident_inspector":_close_tool_window(frame)
 _notify("已修改提议。愿意尝试不等于保证到岗；请同时看通路、疲劳与边界。")
func _change_approach(index:int) -> void:
 if not _tutorial_action_allowed(["ack_open_plan"]):return
 if ecology.running or sim.state.phase!="planning":return
 board.assignments[selected_id].approach=SIM.APPROACHES[index]
 _preview()
func _toggle_floor() -> void:
 if world==null or _pcg_habitat==null:return
 var next_floor:int=1 if world.preview_floor==2 else 2
 # 鍒嗗眰闅旂锛氫笂涓嬪眰鍙兘璧版ゼ姊€斺€旀妸瑙嗚閫佸埌鍙︿竴灞傜殑妤兼钀界偣鍐嶅垏灞?
 var here: Dictionary=_pcg_habitat.stair_at(world.target, 999.0)
 if here.is_empty():
  world.set_preview_floor(next_floor)
 else:
  world.focus_point(Vector2(here.get("partner", Vector2.ZERO)), next_floor)
 if event_tape!=null:
  event_tape.text="已切换到第%d层。上下层不直接连通，只能通过楼梯连接。" % next_floor

## 浜?*姝ゅ埢**鍦ㄥ摢涓垎鍖恒€傛敞鎰忥細涓嶈兘鎷挎帓鐝换鍔℃帹 鈥斺€?閭ｆ牱"琚畨鎺掑埌鍑€姘撮棿"灏辩瓑浜?浜哄凡缁忓湪鍑€姘撮棿"锛?
## 璁炬柦浜や簰浼氬彉鎴愰殧绌烘搷浣溿€?
func _actor_present_zone(pid:String) -> int:
 if world!=null and world.has_method("zone_of_actor"):
  var zi=int(world.zone_of_actor(pid))
  if zi>=0:return zi
 var ap:Dictionary=sim.state.get("actor_positions",{})
 if world!=null and world.has_method("zone_of_position") and ap.has(pid):
  var v=ap[pid]
  return int(world.zone_of_position(Vector2(float(v.x),float(v.y))))
 return -1


func _open_bench(station_id:String) -> void:
 var PANEL=load("res://bench_panel.gd")
 if PANEL==null or selected_id=="":
  return
 var p=PANEL.new()
 add_child(p)
 p.setup(sim,selected_id,_actor_present_zone(selected_id),station_id,_resident_name(selected_id))
 p.refresh()
 p.crafted.connect(func(rid:String,ok:bool,text:String):
  _toast(text,"ok" if ok else "bad")
  if ok:
   _refresh_all())


## 鍙屽嚮宀椾綅鏍囪锛氭墦寮€杩欏彴璁炬柦鐨勫伐鍗曘€傛病鏈夊搴旇鏂界殑鏍囪锛堢敵璇夌偣/闅旂瀹わ級鍙粰涓€鍙ユ彁绀恒€?
func _open_bench_for_marker(key:String) -> void:
 var bench:=str(STATION_BENCH.get(key,""))
 if bench=="":
  _toast("这里只是岗位，不是能动手的设施")
  return
 if selected_id=="":
  _toast("鍏堥€変竴涓汉")
  return
 if ecology.running:
  _toast("鏈姝ｅ湪鎵ц锛岀瓑缁撶畻鍚庡啀鍔ㄦ墜")
  return
 _open_bench(bench)


## 鍗曞嚮宀椾綅鏍囪锛氬畨鎺掑矖浣嶏紙鍘熻涓轰笉鍙橈紝鏁欏姝ラ渚濊禆瀹冿級銆?
func _choose_station(key:String) -> void:
 if ecology.running or sim.state.phase!="planning":
  _notify("本段正在执行，不能修改已下达的安排。")
  return
 var task=key if SIM.TASKS.has(key) else ("archive" if key=="appeal" else "care")
 _change_task(SIM.TASK_ORDER.find(task))
 var zone=int(ecology.LAYOUT.STATIONS[key].zone)
 world.follow_actor=false;world.focus_zone(zone)
 if STATION_BENCH.has(key):
  _toast("已安排「%s」。他走到这台设施旁后，双击标记即可开工。" % str(ecology.LAYOUT.STATIONS[key].name))
func _preview() -> void:
 if ecology.running or sim.state.phase!="planning":
  world.preview_route(PackedVector2Array());return
 var a:Dictionary=ecology.actors[selected_id]
 var field_order:Dictionary=board.get("field_search",{})
 if field_order.get("resident_id", "")==selected_id:
  var route:Dictionary=SIM.FIELD.route(_pcg_habitat,sim.field_search_spec(board),a.position)
  world.preview_route(route.get("outbound",PackedVector2Array()),route.get("inbound",PackedVector2Array()))
  return
 var destination=ecology.layout.station(str(board.assignments[selected_id].task))
 world.preview_route(ecology.layout.path(a.position,destination))

func _begin_segment() -> void:
 if ecology.running:return
 if not _tutorial_action_allowed(["execute"]):return
 if sim.state.phase!="planning":_notify("先完成当前段的复核，再开始下一段。");return
 var errors: Array=sim.validate_board(board)
 if not errors.is_empty():_notify(" / ".join(errors));return
 if tutorial_mode:
  _make_tutorial_checkpoint("guided_segment" if guide.step==7 else "open_segment")
 _restore_present()
 _close_modal()
 current_events=[]
 ecology.frames=[]
 # 涓栫晫浜嬩欢瑕佺敤鐢熸垚妯″瀷鍐欓偅涓€鍙ヨ瘽锛涘鎴风鎯版€у缓涓€娆★紝涔嬪悗澶嶇敤
 sim.set_chat_client(_gen_client())
 var err: Array=ecology.begin(board)
 if not err.is_empty():_notify(" / ".join(err));return
 guide.accept("execute")
 world.preview_route(PackedVector2Array())
 _refresh_all()
 _notify("正在执行：公共位置和动作可见，私下动机与未公开材料不自动变成已知。")
func _on_event(e:Dictionary) -> void:
 current_events.append(e)
 event_tape.text=str(e.text)
 if feedback!=null:
  var kind:=str(e.get("kind", ""))
  var text:=str(e.get("text", ""))
  if kind in ["blocked","unfinished"]:feedback.play([{ "at":0.0,"kind":"fail","text":text }])
  elif kind in ["encounter","queue"]:feedback.play([{ "at":0.0,"kind":"wait","text":text }])
  elif kind=="refusal":feedback.play([{ "at":0.0,"kind":"refuse","text":text }])
  elif kind=="action":feedback.play([{ "at":0.0,"kind":"done","text":text }])
func _on_completed(result:Dictionary) -> void:
 if not result.get("ok",false):_notify("结算失败："+str(result));return
 if tutorial_mode and _tutorial_checkpoint_note=="guided_segment":
  var failure:=_tutorial_segment_failure_reason()
  if failure!="":
   restore_tutorial_checkpoint()
   _notify(_tr("tutorial.rollback.failure", "教学保护：%s。已恢复本段开始前的安排，请调整后重试。") % failure)
   return
 if tutorial_mode and _tutorial_step_event()=="review_feedback" and not bool(sim.state.get("tutorial_conflict_added",false)):
  _ensure_tutorial_conflict()
 if tutorial_mode:
  _make_tutorial_checkpoint("review_%02d" % guide.step)
  if _tutorial_step_event()=="review_feedback" or _tutorial_step_event()=="inspect_report":
   _goto_tab("报告")
 time_slider.set_value_no_signal(ecology.duration)
 world.refresh(sim.state)
 _refresh_all()
 var fb:Dictionary=sim.feedback_view()
 var receipt:Dictionary=sim.state.get("field_receipt",{})
 var outcome:=str(receipt.text) if not receipt.is_empty() else "检查本段结果、物资变化和不同来源的记录。"
 _notify(str(fb.get("headline","鏈缁撴潫")) + "\n" + outcome)

func _ensure_tutorial_conflict() -> void:
 if not tutorial_mode or bool(sim.state.get("tutorial_conflict_added",false)):
  return
 var people:Array=sim.state.get("residents",[])
 if people.size()<2:
  return
 var sys:Dictionary=sim.state.get("systems",{})
 var emergence:Dictionary=sys.get("emergence",{})
 var events:Array=emergence.get("events",[])
 var first:Dictionary=people[0]
 var second:Dictionary=people[1]
 events.append({
  "id":"tutorial_handover_conflict_01","template":"tutorial_fixed_conflict",
  "label":"","text":"","situation":"","cause":"","decision_hint":"","source":"","limit":"",
  "severity":0.72,"tension":0.76,"a":str(first.get("id","")),"b":str(second.get("id","")),
  "dominant":"conflict","state":"pending","created_tick":int(sys.get("tick",0)),
  "report_turn":int(sim.state.get("turn",0)),"age":0,"tutorial_fixed":true
 })
 emergence["events"]=events
 sys["emergence"]=emergence
 sim.state["systems"]=sys
 sim.state["tutorial_conflict_added"]=true

func has_tutorial_checkpoint() -> bool:
 return tutorial_mode and not _tutorial_checkpoint.is_empty()

func _make_tutorial_checkpoint(note:String="step") -> void:
 if not tutorial_mode or sim==null or ecology.running:return
 for id in ecology.actors:
  var pos:Vector2=ecology.actors[id].position
  sim.state.actor_positions[id]=[pos.x,pos.y]
 sim.state.rng_state=sim.rng.state
 var resource_state:Dictionary={}
 if survival!=null and survival.resource!=null:
  resource_state={
   "stacks":survival.resource.stacks.duplicate(true),
   "next_id":int(survival.resource._next_id),
   "rng_state":str(survival.resource.rng.state),
   "blocked_rooms":survival.resource.blocked_rooms.duplicate(true)
  }
 _tutorial_checkpoint={
  "state":sim.state.duplicate(true),
  "resource_state":resource_state,
  "board":board.duplicate(true),
  "guide":guide.payload(),
  "selected_id":str(selected_id),
  "note":note
 }
 _tutorial_checkpoint_note=note
 _last_tutorial_checkpoint_step=guide.step

func restore_tutorial_checkpoint() -> void:
 if not has_tutorial_checkpoint():return
 _close_modal()
 for frame in tool_windows.duplicate():
  if is_instance_valid(frame):_close_tool_window(frame)
 sim.state=(_tutorial_checkpoint.state as Dictionary).duplicate(true)
 sim.rng.seed=int(sim.state.get("seed",1))
 sim.rng.state=int(sim.state.get("rng_state",sim.rng.state))
 var habitat=preload("res://pcg_habitat.gd").new()
 if not habitat.setup(int(sim.state.get("seed",1))):
  _notify(_tr("tutorial.rollback.failed", "保护点无法重建，教学状态未改动。"))
  return
 _pcg_habitat=habitat
 sim._layout_override=habitat
 survival=SURVIVAL.new()
 survival.setup(int(sim.state.get("seed",1)),sim.state.get("manifest",habitat.manifest))
 sim._survival_res=survival
 var resource_state:Dictionary=_tutorial_checkpoint.get("resource_state",{})
 if not resource_state.is_empty():
  survival.resource.stacks=(resource_state.get("stacks",[]) as Array).duplicate(true)
  survival.resource._next_id=int(resource_state.get("next_id",1))
  survival.resource.rng.state=int(resource_state.get("rng_state",survival.resource.rng.state))
  survival.resource.set_blocked_rooms(resource_state.get("blocked_rooms",{}))
 else:
  survival.apply_starting_supplies(habitat.manifest,sim.state.get("stock",{}))
 ecology.attach_layout(habitat)
 ecology.setup(sim)
 ecology.events=(sim.state.get("scene_events",[]) as Array).duplicate(true)
 ecology.frames=(sim.state.get("scene_frames",[]) as Array).duplicate(true)
 ecology.running=false
 ecology.paused=false
 ecology.elapsed=ecology.duration if str(sim.state.get("phase","planning"))=="review" else 0.0
 board=(_tutorial_checkpoint.get("board",sim.default_board()) as Dictionary).duplicate(true)
 if board.is_empty():board=sim.default_board()
 current_events=ecology.events.duplicate(true)
 replaying=false
 wheel_requested=false
 _build_presence_rail()
 if is_instance_valid(world):
  world.attach_habitat(habitat)
  _apply_room_locks()
  world.refresh(sim.state)
  world.bind_ecology(ecology)
 guide.restore(_tutorial_checkpoint.get("guide",{}))
 var restore_id:=str(_tutorial_checkpoint.get("selected_id",""))
 if restore_id.is_empty() or not ecology.actors.has(restore_id):
  _select_first_person()
 else:
  _select_person(restore_id,false)
 _close_modal()
 _refresh_all()
 if is_instance_valid(tutorial_overlay):tutorial_overlay.refresh()
 _notify(_tr("tutorial.rollback.restored", "已回到教学保护点。"))

func _tutorial_segment_failure_reason() -> String:
 if _tutorial_checkpoint.is_empty():return ""
 var before:Dictionary=_tutorial_checkpoint.get("state",{})
 var old_deaths:Array=before.get("deaths",[])
 var deaths:Array=sim.state.get("deaths",[])
 var new_death:=deaths.size()>old_deaths.size()
 var new_unserved:=int(sim.state.get("unserved",0))>int(before.get("unserved",0))
 var old_sick:=0
 var new_sick:=0
 for p in before.get("residents",[]):
  if bool(p.get("sick",false)):old_sick+=1
 for p in sim.state.get("residents",[]):
  if bool(p.get("sick",false)):new_sick+=1
 var new_sickness:=new_sick>old_sick
 var new_coercion:=int(sim.state.get("coercions",0))>int(before.get("coercions",0))
 var new_privacy_breach:=int(sim.state.get("privacy_breaches",0))>int(before.get("privacy_breaches",0))
 var no_new_report:bool=(sim.state.get("reports",[]) as Array).size()<=(before.get("reports",[]) as Array).size()
 for objective in sim.state.get("objectives",[]):
  var rule:Dictionary=objective
  for condition in rule.get("tutorial_fail_if",[]):
   match str(condition):
     "new_death":if new_death:return _tr("tutorial.rollback.death","出现了死亡结果")
     "new_unserved":if new_unserved:return _tr("tutorial.rollback.shortage","本段出现未满足供给")
     "new_sickness":if new_sickness:return _tr("tutorial.rollback.sickness","病弱人数增加")
     "new_coercion":if new_coercion:return _tr("tutorial.rollback.coercion","出现了强制处置")
     "new_privacy_breach":if new_privacy_breach:return _tr("tutorial.rollback.privacy","发生了未授权的信息扩散")
     "no_new_report":if no_new_report:return _tr("tutorial.rollback.no_report","本段没有生成交接报告")
 if new_death:return _tr("tutorial.rollback.death","出现了死亡结果")
 if new_unserved:return _tr("tutorial.rollback.shortage","本段出现未满足供给")
 if new_sickness:return _tr("tutorial.rollback.sickness","鐥呭急浜烘暟澧炲姞")
 return ""

func _toggle_pause() -> void:
 ecology.paused=not ecology.paused
 _refresh_activity()
func _single_step() -> void:
 if not ecology.running:return
 ecology.paused=false;ecology.advance(.25);ecology.paused=true
 _refresh_activity()
## 鎶婂瓨閲?瑙﹀彂鍣?娈靛彿鎺ㄥ埌宸﹀崐灞忔娊灞?
func _sync_drawer() -> void:
 if res_drawer==null:return
 var st:Dictionary=sim.player_registered_stock()
 var vals:Dictionary={"food":int(st.get("food",0)),
  "water":int(st.get("water",0)),"water_untreated":int(st.get("water_untreated",0)),"parts":int(st.get("parts",0)),
  "filter":int(st.get("filter",0)),
  "tools":int(st.get("tool",0))}
 res_drawer.set_collectibles(sim.collectible_rows())
 res_drawer.set_pickups(_pickup_rows())
 res_drawer.set_stocks(vals)
 if sim!=null and res_drawer.has_method("set_survival_brief"):
  res_drawer.set_survival_brief(sim.resource_brief())
  if sim!=null and res_drawer.has_method("set_feedback"):
   res_drawer.set_feedback(sim.feedback_view())
 res_drawer.set_reality(int(sim.state.get("tp",0)),
  int(sim.state.get("distortion",0)))
 var seg:=int(sim.state.get("segment",1))
 var total:=int(sim.state.get("segment_total",3))
 res_drawer.set_segment(seg,total)


func _next_segment() -> void:
 if ecology.running:return
 if not _tutorial_action_allowed(["next"]):return
 if sim.state.finished:_show_ending();return
 if sim.state.phase!="review":_notify("先完成当前段的安排与执行。");return
 _restore_present()
 sim.acknowledge_review()
 board=sim.state.last_board.duplicate(true)
 board.erase("field_search")
 board.isolate="";board.reason=""
 ecology.idle_goals.clear()
 for id in ecology.actors:
  ecology.actors[id].status="idle";ecology.actors[id].label="自主活动 / 准备下一段"
 guide.accept("next")
 _close_modal()
 _refresh_all()
 _preview()
 _notify("人物位置和已发生的后果继续保留。可调整任务、供给与记录权限。")

func _seek_time(value:float) -> void:
 if ecology.running or ecology.frames.is_empty():return
 var frame:Dictionary=ecology.frames[0]
 for candidate in ecology.frames:
  if float(candidate.time)>value:break
  frame=candidate
 world.show_recorded_frame(frame)
 replaying=true
 time_label.text=_clock(value)
 _refresh_activity()
func _restore_present() -> void:
 replaying=false
 if is_instance_valid(world):world.clear_recorded_frame()
 if is_instance_valid(time_slider):time_slider.set_value_no_signal(ecology.elapsed)

func _modal(title:String) -> VBoxContainer:
 _close_modal()
 modal_prior_pause=ecology.paused
 ecology.paused=true
 modal=Control.new();modal.set_anchors_and_offsets_preset(PRESET_FULL_RECT);add_child(modal)
 modal.set_meta("pause_tutorial_overlay",tutorial_mode)
 if tutorial_mode and is_instance_valid(tutorial_overlay):tutorial_overlay.hide()
 var dim=ColorRect.new();dim.color=Color(0.02,.04,.055,.94);dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT);modal.add_child(dim)
 var margins=MarginContainer.new();margins.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 for side in ["left","right"]:margins.add_theme_constant_override("margin_"+side,24)
 for side in ["top","bottom"]:margins.add_theme_constant_override("margin_"+side,24)
 modal.add_child(margins)
 var panel=PanelContainer.new();margins.add_child(panel)
 modal_content=VBoxContainer.new();modal_content.add_theme_constant_override("separation",12);panel.add_child(modal_content)
 var header=HBoxContainer.new();modal_content.add_child(header)
 header.add_child(_label(title,22,C.accent));_space(header);header.add_child(_button("杩斿洖鍦烘櫙  [Esc]",_close_modal))
 header.get_child(2).visible=not tutorial_mode
 modal_title=title
 return modal_content
func _close_modal() -> void:
 var resume_overlay:=false
 if is_instance_valid(modal):
  resume_overlay=bool(modal.get_meta("pause_tutorial_overlay",false))
  remove_child(modal);modal.queue_free()
  ecology.paused=modal_prior_pause
 modal=null;graph_view=null;intro_open=false
 if resume_overlay and is_instance_valid(tutorial_overlay):tutorial_overlay.refresh()
 _refresh_activity()

func _show_dispatch() -> void:
 if not _tutorial_action_allowed(["route", "open_dispatch", "ack_open_plan"]):return
 var col=_modal("调度与权限 / 下一步条件")
 if _tutorial_step_event()=="open_dispatch":guide.accept("open_dispatch")
 col.add_child(_wrap("每人一个主要安排。居民可能拒绝、后撤或转向互助；行程和对象排队共用本段时间。",14,C.text))
 var policy_row=HBoxContainer.new();policy_row.add_theme_constant_override("separation",12);col.add_child(policy_row)
 for spec in [["领取窗口",SIM.ROUTE_LABELS,SIM.ROUTES,"route"],["配给顺序",SIM.ALLOCATION_LABELS,SIM.ALLOCATIONS,"allocation"],["档案用途",SIM.RECORD_LABELS,SIM.RECORDS,"records"]]:
  var box=_frame(spec[0],policy_row);box.get_parent().size_flags_horizontal=SIZE_EXPAND_FILL
  var values:Array=spec[2]
  var key:String=spec[3]
  var option=_option(spec[1],func(i):_policy_changed(key,values,i))
  option.name="Policy_"+key
  if key=="route":option.set_meta("tutorial_id","调度里的领取窗口")
  option.select(maxi(0,values.find(board[key])));option.disabled=ecology.running or sim.state.phase!="planning";box.add_child(option)
 var scroll=ScrollContainer.new();scroll.size_flags_vertical=SIZE_EXPAND_FILL;col.add_child(scroll)
 var rows=VBoxContainer.new();rows.size_flags_horizontal=SIZE_EXPAND_FILL;rows.add_theme_constant_override("separation",7);scroll.add_child(rows)
 for p in sim.state.residents:
  var card=_frame("",rows);var row=HBoxContainer.new();card.add_child(row)
  var person=_button(p.name+" · 疲劳 "+str(p.fatigue),func():_select_person(p.id));person.custom_minimum_size.x=155;row.add_child(person)
  var task_names=[]
  for key in SIM.TASK_ORDER:task_names.append("%s · %s" % [SIM.TASKS[key].label,SIM.TASKS[key].get("lived","")])
  var task=_option(task_names,func(i):
    if not _tutorial_action_allowed(["assign", "ack_open_plan"]):return
    if ecology.running or sim.state.phase!="planning":return
    var next_task:=str(SIM.TASK_ORDER[i])
    var previous_task:=str(board.assignments[p.id].task)
    board.assignments[p.id].task=next_task
    selected_id=p.id
    if previous_task!=next_task:_tutorial_assignment_changed(str(p.id))
    _refresh_selection();_preview())
  task.set_meta("tutorial_id","调度安排")
  task.select(maxi(0,SIM.TASK_ORDER.find(board.assignments[p.id].task)));task.custom_minimum_size.x=220;task.disabled=ecology.running or sim.state.phase!="planning";row.add_child(task)
  var approach=_option(SIM.APPROACH_LABELS,func(i):board.assignments[p.id].approach=SIM.APPROACHES[i])
  approach.select(maxi(0,SIM.APPROACHES.find(board.assignments[p.id].approach)));approach.custom_minimum_size.x=180;approach.disabled=task.disabled;row.add_child(approach)
  var hint=_wrap(sim.known_hint(p.id,board.assignments[p.id].task,board.assignments[p.id].approach,board),12,C.muted);row.add_child(hint)
 var restriction=HBoxContainer.new();col.add_child(restriction)
 restriction.add_child(_label("限期隔离（需理由）",13,C.amber))
 var targets=["不申请"]
 for p in sim.state.residents:targets.append(p.name)
 var isolation=_option(targets,func(i):board.isolate="" if i==0 else sim.state.residents[i-1].id)
 isolation.disabled=ecology.running or sim.state.phase!="planning";restriction.add_child(isolation)
 for i in range(sim.state.residents.size()):
  if sim.state.residents[i].id==str(board.get("isolate","")):isolation.select(i+1)
 var reason=LineEdit.new();reason.placeholder_text="理由与执行责任；仅一段，下一段到期复核";reason.text=str(board.get("reason",""));reason.size_flags_horizontal=SIZE_EXPAND_FILL;reason.text_changed.connect(func(text):board.reason=text);reason.editable=not isolation.disabled;restriction.add_child(reason)
 var attribution=HBoxContainer.new();col.add_child(attribution)
 attribution.add_child(_label("本班归因",13,C.muted))
 var attr=_option(["保留未知","主要归于个体","指出制度 / 环境"],func(i):board.attribution=["unknown","individual","system"][i]);attr.select(maxi(0,["unknown","individual","system"].find(board.get("attribution","unknown"))));attribution.add_child(attr)
 attribution.add_child(_wrap("评审标准并非永恒正常。归因有后果，但不生成一个道德总分。",12))
 col.add_child(_button("保存这份安排并返回场景",func():_close_modal();_refresh_all();_preview()))
 if is_instance_valid(tutorial_overlay):tutorial_overlay.refresh()

func _show_events() -> void:
 var col=_modal("鐜板満璁板綍 / 鏃堕棿銆佸璞′笌浜虹墿")
 col.add_child(_wrap("点击事件查看依据；回看只移动观察镜头与历史影像，不改写当前世界。",13))
 var split=HSplitContainer.new();split.size_flags_vertical=SIZE_EXPAND_FILL;split.split_offset=410;col.add_child(split)
 var list=ItemList.new();list.custom_minimum_size.x=340;list.size_flags_horizontal=SIZE_EXPAND_FILL;split.add_child(list)
 var detail=_rich(Vector2(400,300));split.add_child(detail)
 var events:Array=ecology.events if not ecology.events.is_empty() else sim.state.get("scene_events",[])
 for e in events:list.add_item("%04.1fs · %s · %s" % [float(e.time),str(e.kind),str(e.text).left(25)])
 list.item_selected.connect(func(i):
  selected_event=events[i]
  detail.text=_event_text(selected_event)
  if not ecology.running:guide.accept("inspect_event")
 )
 var locate=_button("瀹氫綅鍒拌鏃跺埢 / 鐩稿叧浜虹墿",func():
  if selected_event.is_empty():return
  var e=selected_event.duplicate(true)
  _close_modal()
  if not ecology.running:_seek_time(float(e.time));time_slider.set_value_no_signal(float(e.time))
  if not e.people.is_empty():_select_person(str(e.people[0]),false);world.focus_person(str(e.people[0]))
 )
 locate.name="LocateEvent"
 col.add_child(locate)
 if events.is_empty():detail.text="尚无本段现场记录。先返回场景，安排并开始一个行动时段。"
func _event_text(e:Dictionary) -> String:
 return "[font_size=24]"+str(e.kind)+" / "+str(e.time)+"s[/font_size]\n\n"+str(e.text)+"\n\n[color=#a4c6a8]来源[/color]\n"+str(e.source)+"\n\n依据："+str(e.basis)+"\n\n[color=#d9b983]边界[/color]\n"+str(e.limit)

func _show_reports() -> void:
 if not _tutorial_action_allowed(["inspect_report"]):return
 var col=_modal(_tr("ui.window.reports", "Reports / Sources"))
 var reports:Array=sim.state.get("reports",[])
 col.add_child(_wrap(_tr("ui.report.choose_source", "选择一条记录，核对依据与限制。"),14,C.text))
 var split=HSplitContainer.new();split.size_flags_vertical=SIZE_EXPAND_FILL;split.split_offset=360;col.add_child(split)
 var list=ItemList.new();list.custom_minimum_size.x=310;list.size_flags_horizontal=SIZE_EXPAND_FILL;split.add_child(list)
 var detail=_rich(Vector2(500,300));split.add_child(detail)
 for r in reports:list.add_item(str(r.get("source",""))+" / "+str(r.get("kind","")))
 list.item_selected.connect(func(i):selected_report=reports[i];detail.text=_report_view(reports[i]))
 var provenance_button:=_button(_tr("ui.report.verify_source", "鏍稿杩欐潯鏉愭枡鐨勬潵婧愪笌闄愬埗"),func():
  if selected_report.is_empty():_notify(_tr("ui.report.select_first", "先选择一条材料。"));return
  guide.accept("inspect_report")
  detail.text+="\n\n[color=#a4c6a8]"+_tr("ui.report.reviewed", "已阅读来源与限制。保留不确定，不把引述写成唯一事实。")+"[/color]")
 provenance_button.name="ReportProvenance"
 provenance_button.set_meta("tutorial_id","核对材料来源")
 col.add_child(provenance_button)

func _show_graph() -> void:
  if is_instance_valid(experience_frame):
   return
  _close_psyche_side()
  experience_frame=PanelContainer.new()
  experience_frame.name="ExperienceVoxelSide"
  experience_frame.anchor_left=1.0
  experience_frame.anchor_right=1.0
  experience_frame.anchor_top=0.0
  experience_frame.anchor_bottom=1.0
  experience_frame.grow_horizontal=Control.GROW_DIRECTION_BEGIN
  experience_frame.grow_vertical=Control.GROW_DIRECTION_BOTH
  experience_frame.offset_left=-810.0
  experience_frame.offset_right=-14.0
  experience_frame.offset_top=92.0
  experience_frame.offset_bottom=-54.0
  add_child(experience_frame)
  experience_panel=preload("res://experience_voxel_panel.gd").new()
  experience_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
  experience_panel.setup(sim,selected_id)
  experience_frame.add_child(experience_panel)
  experience_panel.closed.connect(_close_experience_side)
  experience_panel.graph_expanded.connect(func():guide.accept("inspect_graph"))
  data_dock.visible=false
  _notify("体素经验图谱已打开：选择经历、行为或关系主枝。")

func _close_experience_side() -> void:
  if is_instance_valid(experience_frame):
   experience_frame.queue_free()
  experience_frame=null
  experience_panel=null
  if is_instance_valid(data_dock):
   data_dock.visible=true
  _refresh_all()

func _graph_selected(n:Dictionary) -> void:
  graph_current=n

func _build_tutorial_overlay() -> void:
 var overlay=preload("res://tutorial_overlay.gd").new()
 add_child(overlay)
 overlay.setup(self,guide)
 tutorial_overlay=overlay

func _guide_key_prefix(step_number:int) -> String:
 return "tutorial.campaign.step%02d." % step_number if guide.campaign_mode else "tutorial.step%02d." % step_number

func _tutorial_step_event() -> String:
 return str(guide.current().get("event", "")) if tutorial_mode else ""

func _tutorial_action_allowed(events:Array[String]) -> bool:
 if not tutorial_mode:return true
 if events.has(_tutorial_step_event()):return true
 _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))
 return false

func _tutorial_assignment_changed(resident_id:String) -> void:
 if not tutorial_mode:
  guide.accept("assign")
 elif _tutorial_step_event()=="ack_open_plan":
  guide.record_assignment(resident_id)
 elif _tutorial_step_event()=="assign":
  guide.accept("assign")

func _request_tutorial_finish() -> void:
 if tutorial_mode and guide.completed:
  tutorial_finish_requested.emit()

func _refresh_guide() -> void:
 var step_int:int=guide.step
 var total:int=guide.steps().size()
 # 鈶?鍏ㄥ眬鏉?
 if is_instance_valid(guide_bar):
  guide_bar.visible=guide.enabled and not guide.completed
  if guide.completed:
   guide_bar_progress.text="%d/%d" % [total,total]
   guide_bar_title.text=_tr("tutorial.complete","寮曞瀹屾垚")
   guide_bar_hint.text=_tr("tutorial.complete_hint","接下来由你安排本班工作。")
  elif not guide.enabled:
   guide_bar_progress.text=_tr("tutorial.skipped_short","已跳过")
   guide_bar_title.text=_tr("tutorial.skipped","引导已跳过")
   guide_bar_hint.text=_tr("tutorial.restart_hint","点「重做」恢复八步引导。")
  else:
   guide_bar_progress.text="%d/%d" % [step_int+1,total]
   guide_bar_title.text=_tr(_guide_key_prefix(step_int+1)+"title",str(guide.steps()[step_int].get("title","")))
   var tab:=str(guide.steps()[step_int].get("tab",""))
   var target:=guide.current_target()
   guide_bar_hint.text=_tr(_guide_key_prefix(step_int+1)+"body",str(guide.steps()[step_int].get("body","")))
   if step_int!=_last_guide_step:
    _last_guide_step=step_int
    if tab in ["场景","人物","事件","报告"] and not ecology.running:_goto_tab(tab)
 sim.state.tutorial=guide.payload()
 if is_instance_valid(tutorial_overlay):
  tutorial_overlay.refresh()
  if tutorial_mode and ecology.running:tutorial_overlay.visible=false
 if tutorial_mode and not ecology.running and str(sim.state.get("phase",""))=="planning" and step_int!=_last_tutorial_checkpoint_step:
  call_deferred("_make_tutorial_checkpoint","step_%02d" % step_int)
 _refresh_focus_panel()

func _show_menu() -> void:
 var col=_modal(_tr("ui.settings.title", "鏆傚仠 / 鏈満娴佺▼"))
 var language_row=HBoxContainer.new();col.add_child(language_row)
 language_row.add_child(_label(_tr("ui.settings.language", "璇█"),14,C.accent))
 language_row.add_child(_button(_tr("ui.settings.language_switch", "语言已切换：%s") % locale.locale_label(),func():_switch_locale();_show_menu()))
 if tutorial_mode:
  col.add_child(_wrap(_tr("tutorial.mandatory_hint", "教学必须完成。退出后重新选择教学，将从头开始。"),14,C.muted))
  col.add_child(_button(_tr("ui.settings.close", "杩斿洖鏁欏"),_close_modal))
  return
 var manifest:Dictionary=sim.state.get("manifest",{})
 var actual_seed:=str(_pcg_habitat.seed_used) if _pcg_habitat!=null else "无（固定布局）"
 col.add_child(_wrap(_tr("ui.settings.seed_info","请求 Seed %s · 建筑 Seed %s · 版本 %s / %s · 内容 %s") % [str(sim.state.seed),actual_seed,str(manifest.get("generator_version",_tr("ui.settings.fixed_layout","固定布局"))),str(manifest.get("schema","未知")),str(manifest.get("content_layer",{}).get("version",_tr("ui.settings.none","无")))],13,C.accent))
 col.add_child(_wrap(_tr("ui.settings.model_note","模型能力：行动建议可在规划期主动请求；交接草稿从报告页生成。设备由本机运行时探测；无兼容 GPU 时使用 CPU。"),13,C.accent))
 col.add_child(_wrap(_tr("ui.settings.save_note","运行中不能保存半个结算时段；请先结束本段。新生态不继承旧流程的资源、关系或权限。"),15,C.text))
 col.add_child(_localized_button("ui.settings.save_run",_save_run))
 col.add_child(_localized_button("ui.settings.load_run",_load_run))
 var row=HBoxContainer.new();col.add_child(row)
 var seed=LineEdit.new();seed.text=str(sim.state.seed);seed.placeholder_text="鏁板瓧Seed";row.add_child(seed)
 row.add_child(_button("用此Seed重新生成生态",func():
  if ecology.running:_notify("先完成当前时段，避免丢失未结算过程。");return
  if not seed.text.is_valid_int():return
  _new_run(int(seed.text));_close_modal()
 ))
 col.add_child(_button("鏉愯川 / 绌洪棿瀹￠槄 [F6]",_open_visual_lab))
 col.add_child(_button("鍏紶绛涢€夊€欓€夊弬鑰?[F7]",_open_asset_gallery))
 col.add_child(_wrap("当前仍是程序模块与行为原型。局部避让不是完整人群物理；图谱不是可诊断心理模型。远程模型默认关闭。",14))
func _save_run() -> void:
 if tutorial_mode:
  _notify(_tr("tutorial.no_save", "教学档不写入正式存档；退出后重新选择教学将从头开始。"))
  return
 if ecology.running:_notify("行动时段尚未结束，请先完成结算。");return
 for id in ecology.actors:
  var pos:Vector2=ecology.actors[id].position
  sim.state.actor_positions[id]=[pos.x,pos.y]
 sim.state.tutorial=guide.payload()
 _refresh_focus_panel()
 var error=sim.save_game()
 _notify("已保存人物位置、流程状态与教程步骤。\n位置："+str(sim.last_save_path) if error==OK else "存档失败："+error_string(error)+"。请检查用户数据目录和游戏目录是否可写。")
func _load_run() -> void:
 if tutorial_mode:
  _notify(_tr("tutorial.no_load", "教学档不读取正式存档；退出后重新选择教学将从头开始。"))
  return
 if ecology.running:_notify("请先完成本段，再载入存档。");return
 var error=sim.load_game()
 if error!=OK:_notify("读档失败："+error_string(error));return
 var habitat=preload("res://pcg_habitat.gd").new()
 if not habitat.setup(int(sim.state.seed)):
  _notify("存档楼层无法重建；本次读档已停止，未替换当前空间。")
  return
 _pcg_habitat=habitat
 sim._layout_override=habitat
 survival=sim._survival_res
 world.attach_habitat(habitat)
 _apply_room_locks()
 board=sim.state.get("last_board",sim.default_board()).duplicate(true)
 if board.is_empty():board=sim.default_board()
 board.erase("field_search")
 ecology.attach_layout(habitat)
 ecology.setup(sim)
 for frame in tool_windows.duplicate():
  if is_instance_valid(frame):_close_tool_window(frame)
 wheel_requested=false
 _build_presence_rail()
 ecology.events=sim.state.get("scene_events",[]).duplicate(true)
 ecology.frames=sim.state.get("scene_frames",[]).duplicate(true)
 ecology.elapsed=ecology.duration if sim.state.phase!="planning" else 0.0
 world.refresh(sim.state);world.bind_ecology(ecology)
 guide.restore(sim.state.get("tutorial",{}))
 _close_modal();_refresh_all();_select_first_person()
 _notify("已恢复本流程位置与后果。\n位置："+str(sim.last_save_path))
func _new_run(seed:int) -> void:
 var habitat=preload("res://pcg_habitat.gd").new()
 if not habitat.setup(seed):
  _notify("新生态的建筑生成失败；当前流程未更改。")
  return
 var count:int=sim.state.residents.size()
 var starting:Dictionary={"food":int(sim.config.get("initial_rations",16)),"water":int(sim.config.get("initial_water",22)),"parts":int(sim.config.get("initial_parts",8))}
 var next_survival=SURVIVAL.new()
 next_survival.setup(seed, habitat.manifest)
 if not next_survival.apply_starting_supplies(habitat.manifest, starting):
  _notify("新生态起始物资投放失败；当前流程未更改。")
  return
 sim._layout_override=habitat
 sim.new_game(seed, [], count)
 _pcg_habitat=habitat
 sim.state["manifest"]=habitat.manifest.duplicate(true)
 survival=next_survival
 sim._survival_res=survival
 board=sim.default_board()
 ecology.attach_layout(habitat)
 ecology.setup(sim)
 for frame in tool_windows.duplicate():
  if is_instance_valid(frame):_close_tool_window(frame)
 wheel_requested=false
 _build_presence_rail()
 world.attach_habitat(habitat)
 _apply_room_locks()
 ecology.frames=[];ecology.events=[];ecology.elapsed=0;ecology.paused=false
 current_events=[];replaying=false
 _last_surface_snapshot={}
 world.refresh(sim.state);world.bind_ecology(ecology)
 guide.restart();_select_first_person();_refresh_all()
func _show_ending() -> void:
 var col=_modal("鑰楃绾?路 缁堝眬澶嶆牳")
 var e:Dictionary=sim.state.ending
 var text=_rich();col.add_child(text)
 # 姣忔缁撹閮芥爣鍑烘槸璋佺殑鐗堟湰銆佽鐩栧埌鍝噷銆備笉鍚堝苟鎴愪竴涓€屽瑙傛€荤粨銆嶃€?
 var sp:Dictionary=e.get("spokespeople",{})
 text.text="[font_size=29]"+str(e.title)+"[/font_size]\n"
 for block in [["career","职称与身份"],["community","互助与社区"],["testimony","记录与责任"]]:
  var key=block[0]
  var meta:Dictionary=sp.get(key,{})
  text.text+="\n[b]"+str(block[1])+"[/b]"
  if not meta.is_empty():
   text.text+="  [color=#7f9390]（"+str(meta.get("label",""))+"）[/color]"
  text.text+="\n"+str(e[key])
  if not meta.is_empty():
   text.text+="\n[color=#7f9390]这句话没有覆盖："+str(meta.get("covers",""))+"[/color]"
 text.text+="\n\n[color=#a4c6a8]生存与资源结果[/color]\n"
 var survival_result: Dictionary = e.get("survival", sim.state.get("survival", {}))
 text.text+="存活居民：%d · 病弱：%d · 记录死亡：%d\n" % [int(sim.state.residents.size()) - int(survival_result.get("deaths", 0)), int(survival_result.get("sick", 0)), int(survival_result.get("deaths", 0))]
 var gap: Dictionary = survival_result.get("gap", {})
 if not gap.is_empty():
  text.text+="账实差额："+JSON.stringify(gap)+"\n"
 text.text+="\n[color=#a4c6a8]独立指标[/color]\n"
 var axes: Dictionary = e.get("axes", {})
 for key in axes:text.text+=str(key)+"  "+str(axes[key])+"\n"
 text.text+="\n[color=#d9b983]"+str(e.fixed)+"[/color]"
func _open_visual_lab() -> void:
 _close_modal()
 var col=_modal("材质与空间审阅")
 var lab=preload("res://visual_lab.gd").new();lab.state_data=sim.state.duplicate(true);lab.size_flags_horizontal=SIZE_EXPAND_FILL;lab.size_flags_vertical=SIZE_EXPAND_FILL;col.add_child(lab);lab.closed.connect(_close_modal)
func _open_asset_gallery() -> void:
 _close_modal()
 var col=_modal("参考审阅 / 不等于原图复用许可")
 var gallery=preload("res://asset_gallery.gd").new();gallery.size_flags_horizontal=SIZE_EXPAND_FILL;gallery.size_flags_vertical=SIZE_EXPAND_FILL;col.add_child(gallery);gallery.closed.connect(_close_modal)
func _notify(text:String) -> void:
 if notice:notice.text=text
func _unhandled_key_input(event:InputEvent) -> void:
 if not event is InputEventKey or not event.pressed or event.echo:return
 match event.keycode:
  KEY_ESCAPE:
   if is_instance_valid(experience_frame):_close_experience_side()
   elif is_instance_valid(psyche_panel):_close_psyche_side()
   else:_close_modal()
  KEY_SPACE:if modal==null:_toggle_pause()
  KEY_P:if modal==null:_show_dispatch()
  KEY_G:if modal==null:_show_graph()
  KEY_F6:_open_visual_lab()
  KEY_F7:_open_asset_gallery()
