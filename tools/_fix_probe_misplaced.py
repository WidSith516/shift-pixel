import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\root_graph_probe.gd")
s = p.read_text(encoding="utf-8")

# 我的插入误把原来的 SUMMARY/quit/return 行留在了循环里，并且把整段渲染挪到了后面。
# 修法：删掉错位的那三行（107-109 的旧尾巴），把真正的 SUMMARY 放到文件末尾。
bad = '''	print("RT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(0 if failures.is_empty() else 1)
		return

	# 5-7. 真渲染'''
good = '''	# 5-7. 真渲染'''
assert bad in s
s = s.replace(bad, good, 1)
p.write_text(s, encoding="utf-8")
print("misplaced quit removed")
