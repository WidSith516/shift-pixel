from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\sim.gd")
src = p.read_text(encoding="utf-8")

old = '''	var community = "互助网络留下了零散联系，人们仍需决定是否相信彼此。"'''
new = '''	var community = "互助网络留下了零散联系，人们仍需决定是否相信彼此。"
	# 终局不写「客观总结」。每个结论都注名是谁的版本，并标出它覆盖不到哪里。'''
if old in src:
    src = src.replace(old, new, 1)
    print("community note added")
else:
    print("community anchor not found")

# 给 ending 加 spokespeople：每个结论一个发言人
anchor = '	state.ending = {"title":title,"career":career,"community":community,"testimony":testimony,"axes":a,"survival":survival,"fixed":'
if anchor in src:
    inject = '''	# 终局的三段话分别来自三个位置，不是同一个全知叙述者。
	var spokespeople := {
		"career": {"speaker": "institution", "label": "档案结论", "covers": "只覆盖写进档案的部分"},
		"community": {"speaker": "resident", "label": "在场者的版本", "covers": "只覆盖他看见的那几个人"},
		"testimony": {"speaker": "observer", "label": "值班记录的版本", "covers": "只覆盖记录时点在场的动作"},
	}
'''
    src = src.replace(anchor, inject + anchor, 1)
    if '"spokespeople":spokespeople' not in src:
        src = src.replace('"survival":survival,"fixed":', '"survival":survival,"spokespeople":spokespeople,"fixed":', 1)
    print("spokespeople injected")
else:
    print("ending anchor not found")

p.write_text(src, encoding="utf-8")
print("done")
