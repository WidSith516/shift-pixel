extends Control
signal closed
const DATA_PATH = "res://data/asset_review.json"
var records: Array = []
var cards: VBoxContainer
var status: Label
var image_preview: TextureRect
var choice: OptionButton
var notes: TextEdit
var current_id := ""
var decisions: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg=ColorRect.new()
	bg.color=Color("101820")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var outer=MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		outer.add_theme_constant_override("margin_"+side,20)
	add_child(outer)
	var col=VBoxContainer.new()
	outer.add_child(col)
	var head=HBoxContainer.new()
	col.add_child(head)
	var title=Label.new()
	title.text="参考审阅 / 不等于授权复用"
	title.add_theme_font_size_override("font_size",23)
	head.add_child(title)
	var spacer=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var copy=Button.new()
	copy.text="复制全部确认 JSON"
	copy.pressed.connect(_copy_review)
	head.add_child(copy)
	var save=Button.new()
	save.text="保存确认"
	save.pressed.connect(_save_review)
	head.add_child(save)
	var close=Button.new()
	close.text="返回游戏"
	close.pressed.connect(func(): _store_current();closed.emit())
	head.add_child(close)
	status=Label.new()
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status.text="已隔离 27 张 · 参考 6 张 · 不作贴图"
	col.add_child(status)
	var split=HSplitContainer.new()
	split.size_flags_vertical=Control.SIZE_EXPAND_FILL
	split.split_offset=360
	col.add_child(split)
	var sc=ScrollContainer.new()
	sc.custom_minimum_size.x=310
	split.add_child(sc)
	cards=VBoxContainer.new()
	cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sc.add_child(cards)
	var detail=VBoxContainer.new()
	detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	split.add_child(detail)
	image_preview=TextureRect.new()
	image_preview.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	image_preview.size_flags_vertical=Control.SIZE_EXPAND_FILL
	image_preview.custom_minimum_size=Vector2(350,260)
	image_preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image_preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail.add_child(image_preview)
	choice=OptionButton.new()
	for s in ["待确认，不导入","排除，不借鉴","仅信息图谱层级","仅行为切片/时间线","仅情绪族色域与图例","仅肖像/灰阶构图","仅理论阅读，不作系统模型"]:
		choice.add_item(s)
	choice.item_selected.connect(func(_i):_store_current())
	detail.add_child(choice)
	notes=TextEdit.new()
	notes.custom_minimum_size.y=90
	notes.placeholder_text="保留哪一部分、反对哪一部分？原图不作为成品资产。"
	notes.text_changed.connect(_store_current)
	detail.add_child(notes)
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Array: records=parsed
	if FileAccess.file_exists("user://asset_visual_confirmations.json"):
		var old=JSON.parse_string(FileAccess.get_file_as_string("user://asset_visual_confirmations.json"))
		if old is Dictionary: decisions=old.get("decisions",{})
	for r in records:
		if r.get("code","")!="candidate_review": continue
		var b=Button.new()
		b.text=str(r.get("candidate_type","参考"))
		b.custom_minimum_size=Vector2(300,64)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func():_select_record(r))
		cards.add_child(b)
	for r in records:
		if r.get("code","")=="candidate_review":
			_select_record(r)
			break

func _select_record(r: Dictionary) -> void:
	_store_current()
	current_id=""
	var id=str(r.get("source_id",""))
	var path="res://art/review/"+str(r.file)
	var img=Image.new()
	var bytes=FileAccess.get_file_as_bytes(path)
	var error=img.load_jpg_from_buffer(bytes)
	image_preview.texture=ImageTexture.create_from_image(img) if error==OK else null
	var previous: Dictionary=decisions.get(id,{})
	choice.select(clampi(int(previous.get("choice_index",0)),0,choice.item_count-1))
	notes.text=str(previous.get("notes",""))
	current_id=id
	status.text=str(r.get("description",""))+"\n保留原水印；参考用途确认不等于原图版权许可。"

func _store_current() -> void:
	if current_id.is_empty() or choice==null or notes==null:return
	decisions[current_id]={"choice_index":choice.selected,"choice":choice.get_item_text(choice.selected),"notes":notes.text,"original_asset_approved":false}

func _payload() -> String:
	_store_current()
	return JSON.stringify({"schema":1,"decisions":decisions,"notice":"设计维度确认，不授权复用原图；没有自动修改成品资产。"},"\t")

func _copy_review() -> void:
	DisplayServer.clipboard_set(_payload())
	status.text="全部选择已复制。可粘贴回聊天；没有发送网络请求。"

func _save_review() -> void:
	var f=FileAccess.open("user://asset_visual_confirmations.json",FileAccess.WRITE)
	if f==null:
		status.text="当前环境不能写用户目录，请用‘复制全部确认JSON’保留选择。"
		return
	f.store_string(_payload())
	status.text="所有参考确认已保存到本机应用数据目录。"
