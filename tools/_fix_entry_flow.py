from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")

# 1) _show_intro 改成按实际名单动态生成，不再硬编码六人
old_start = src.find("func _show_intro() -> void:")
if old_start < 0:
    print("intro not found")
else:
    old_end = src.find("\nfunc ", old_start + 10)
    if old_end < 0:
        old_end = len(src)
    new_intro = '''func _show_intro() -> void:
	# 按实际名单生成，不假设人数；如果是从入局链进来的，说明这是谁带的人。
	var col=_modal("SHIFT / 交班之前")
	intro_open=true
	var n:=sim.state.residents.size()
	var names:Array=[]
	for p in sim.state.residents:
		names.append(str(p.name))
	var roster_line:="、".join(names) if not names.is_empty() else "（名单为空）"
	var scenario_id:=str(sim.state.get("entry",{}).get("scenario_id",""))
	var body=_rich()
	body.text="[font_size=30]你安排条件，\\n不是遥控每一个人。[/font_size]\\n\\n%d 名居民在这栋楼里。你可以安排劳动、领取窗口、档案用途和限期隔离；他们可以合作、后撤、互助、争取或拒绝。\\n\\n[color=#a4c6a8]本班名单[/color]\\n%s\\n\\n[color=#d9b983]接下来[/color]\\n三页：场景看他们在哪、人物看谁、报告看每段发生了什么。一段结束后会自动跳到报告页。\\n\\n右键旋转 · 滚轮缩放 · 左键选人 · 空格暂停 · Esc 返回。" % [n, roster_line]
	col.add_child(body)
	var row=HBoxContainer.new();col.add_child(row)
	row.add_child(_button("开始第一段",func():_close_modal();_goto_tab("场景")))
	row.add_child(_button("先看人物",func():_close_modal();_goto_tab("人物")))

'''
    src = src[:old_start] + new_intro + src[old_end:]
    print("intro rewritten")

# 2) 进楼后不再显示 intro 两次：apply_entry 后调用一次
if "_show_intro()" not in src.split("func _apply_entry")[1][:2000]:
    # 在 _apply_entry 末尾调用
    old2 = ''' survival = SURVIVAL.new()
 survival.setup(world_seed, payload.get("manifest", {}))
 _refresh_all()'''
    new2 = ''' survival = SURVIVAL.new()
 survival.setup(world_seed, payload.get("manifest", {}))
 _refresh_all()
 # 从入局链进来：显示一次「本班名单」，给出下一步
 _show_intro()'''
    if old2 in src:
        src = src.replace(old2, new2, 1)
        print("intro called after entry")
    else:
        print("entry anchor not found")

p.write_text(src, encoding="utf-8")
print("done")
