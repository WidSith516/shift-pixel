extends SceneTree
const BOOT = preload("res://prototype_bootstrap.gd")
func _initialize() -> void:
 call_deferred("run")
func run() -> void:
 var boot=BOOT.new()
 boot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 root.add_child(boot)
 await process_frame
 var entry=boot.get_child(0)
 print("BOOT_ARGS=",OS.get_cmdline_user_args())
 print("MENU_LOCALE=",entry.main_menu.locale.locale)
 var menu_title:Label=entry.main_menu.find_child("GameTitle",true,false)
 print("MENU_TITLE=",menu_title.text if menu_title!=null else "missing")
 if str(entry.main_menu.locale.locale)!="zh_CN" or menu_title==null or str(menu_title.text)!="耗竭线":
  printerr("BOOT_LOCALE_FAIL")
  quit(1)
 entry._on_start_new_requested()
 await process_frame
 print("TITLE_SCREEN_LOCALE=",entry.title_screen.locale.locale)
 print("TITLE_HEADING=",entry.title_screen.get_node_or_null("MarginContainer/HSplitContainer/VBoxContainer/Label"))
 print("TITLE_CARD_COUNT=",entry.title_screen._cards.get_child_count())
 if entry.title_screen._cards.get_child_count()>0:
  var first:Button=entry.title_screen._cards.get_child(0)
  print("FIRST_SCENARIO=",first.text)
  entry.title_screen._on_pick(preload("res://scenario_library.gd").load_all()[0])
  await process_frame
  print("SELECTED_DETAIL=",entry.title_screen._detail.text.substr(0,400))
  if str(first.text).contains("entry.") or str(entry.title_screen._detail.text).contains("entry."):
   printerr("TITLE_TRANSLATION_KEY_LEAK")
   quit(1)
 print("BOOT_LOCALE_PASS")
 quit(0)
