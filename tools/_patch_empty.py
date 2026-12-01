from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\sim.gd")
src = p.read_text(encoding="utf-8")

# 找 execute 里对 residents 为空/全死的处理
anchor = "func default_board() -> Dictionary:"
if anchor in src:
    inject = '''## 所有人都不在了：班次仍然要结束，不能卡住。
func all_dead() -> bool:
	var alive := 0
	for p in state.residents:
		if not bool(p.get("dead", false)):
			alive += 1
	return alive == 0

func default_board() -> Dictionary:'''
    src = src.replace(anchor, inject, 1)
    print("all_dead added")

# execute 开头：全死则直接推进到终局
old = "func execute(board: Dictionary) -> Dictionary:"
# 找到函数体开头
idx = src.find(old)
if idx >= 0:
    # 找函数体第一行
    body_start = src.find("\n", idx) + 1
    # 检查是否已有 all_dead 处理
    head = src[body_start:body_start+400]
    if "all_dead" not in head:
        inject2 = '''	# 全员死亡：不再要求排班，直接推进班次并允许到达终局。
	if all_dead():
		state.turn += 1
		if int(state.shift) < 2:
			state.shift = mini(2, int(state.shift) + 1)
			state.phase = "planning"
		else:
			_finish()
		return {"ok": true, "all_dead": true}
'''
        src = src[:body_start] + inject2 + src[body_start:]
        print("execute guard added")
    else:
        print("guard already present")
else:
    print("execute not found")

p.write_text(src, encoding="utf-8")
print("done")
