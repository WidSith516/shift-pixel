extends Control
signal closed
const VIEW=preload("res://world_view.gd")
var view
var state_data: Dictionary={}
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg=ColorRect.new();bg.color=Color("101820");bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(bg)
	var margin=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,16)
	add_child(margin)
	var col=VBoxContainer.new();margin.add_child(col)
	var bar=HBoxContainer.new();col.add_child(bar)
	var title=Label.new();title.text="材质与空间 / 实机审阅";title.add_theme_font_size_override("font_size",24);bar.add_child(title)
	var spacer=Control.new();spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bar.add_child(spacer)
	var mode=OptionButton.new();mode.add_item("基地切片");mode.add_item("8材质统一灯光样场");bar.add_child(mode)
	var focus=OptionButton.new()
	for s in ["全景","居住","配给","维护","档案","隔离","议事"]:focus.add_item(s)
	bar.add_child(focus)
	var labels=CheckButton.new();labels.text="标注";labels.button_pressed=true;bar.add_child(labels)
	var effects=CheckButton.new();effects.text="雾/高质量";effects.button_pressed=true;bar.add_child(effects)
	var close=Button.new();close.text="返回游戏";close.pressed.connect(func():closed.emit());bar.add_child(close)
	var intro=Label.new();intro.text="拖动旋转 · 滚轮缩放 · 模块化体素 · PBR 程序生成";intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;col.add_child(intro)
	view=VIEW.new();view.size_flags_horizontal=Control.SIZE_EXPAND_FILL;view.size_flags_vertical=Control.SIZE_EXPAND_FILL;col.add_child(view);view.refresh(state_data)
	mode.item_selected.connect(func(i):view.set_view_mode("materials" if i==1 else "base");focus.select(0))
	focus.item_selected.connect(func(i):view.focus_zone(i-1))
	labels.toggled.connect(func(v):view.set_labels(v))
	effects.toggled.connect(func(v):view.set_quality(v))
	var note=Label.new();note.text="";note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;col.add_child(note)
