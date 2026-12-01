import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\resident_creator.gd")
s = p.read_text(encoding="utf-8")
orig = len(s)

old = "\t_avatar_builder.build(p.avatar)"
new = ('\t# 捏人页是特写：走 closeup 档位（0.03 m 格），并把身体状况一起传进去，\n'
       '\t# 这样预览里能看出疲劳/病态的肤色与体态，而不是所有人都一个样。\n'
       '\t_avatar_builder.build(p.avatar, "closeup", {\n'
       '\t\t"fatigue": int(p.get("fatigue", 0)),\n'
       '\t\t"wellness": int(p.get("wellness", 100)),\n'
       '\t\t"sick": bool(p.get("sick", false)),\n'
       '\t\t"injured": bool(p.get("injured", false)),\n'
       '\t\t"anger": int(p.get("anger", 20)),\n'
       '\t})')
assert old in s, "creator build call not found"
s = s.replace(old, new, 1)

p.write_text(s, encoding="utf-8")
print("resident_creator: closeup + body state, delta:", len(s) - orig)