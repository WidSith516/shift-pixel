import pathlib
p = pathlib.Path(r"D:\shift-pixel\prototype\runtime_acceptance_v3.gd")
s = p.read_text(encoding="utf-8")

a = ' app.roster.lin.pressed.emit()'
b = (' # 居民 id 由工厂生成（resident_01…），脚本不能写死人名。\n'
     ' var first_id:String=str(app.roster.keys()[0])\n'
     ' app.roster[first_id].pressed.emit()')
assert a in s
s = s.replace(a, b, 1)

c = 'app.board.assignments.lin.task'
d = 'app.board.assignments[first_id].task'
assert c in s
s = s.replace(c, d, 1)

e = 'app.sim.evidence_graph_for("lin")'
f = 'app.sim.evidence_graph_for(str(app.selected_id))'
if e in s:
    s = s.replace(e, f, 1)

p.write_text(s, encoding="utf-8")
print("ok")
