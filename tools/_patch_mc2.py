from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\main_capture.gd")
src = p.read_text(encoding="utf-8")
# shell._ready() 会重置 sim，所以在 add_child 之后重新注入，并显式带上 voice
old = '''	var shell = SHELL.new()
	shell.sim = sim
	root.add_child(shell)
	for i in range(10):
		await process_frame'''
new = '''	var shell = SHELL.new()
	root.add_child(shell)
	# shell._ready() 会 new_game，所以在它之后重新注入我们自己的状态
	shell.sim = sim
	shell.voice = voice
	for i in range(10):
		await process_frame'''
if old in src:
    src = src.replace(old, new, 1)
else:
    print("anchor A not found")
# 需要先建 voice
old2 = '''	var sim = SIM.new()
	sim.new_game(20261108)'''
new2 = '''	var voice = VOICE.new()
	voice.setup()

	var sim = SIM.new()
	sim.new_game(20261108)'''
if old2 in src:
    src = src.replace(old2, new2, 1)
else:
    print("anchor B not found")
p.write_text(src, encoding="utf-8")
print("patched")
