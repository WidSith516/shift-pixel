import pathlib

# ── world_view：6 个色调改成随人数扩展 ──
p = pathlib.Path(r"D:\shift-pixel\prototype\world_view.gd")
s = p.read_text(encoding="utf-8")

old = 'var region_tints = [Color("a3bcba"),Color("ccba97"),Color("96afbc"),Color("b6a8bd"),Color("b49e9b"),Color("a5b7a3")]'
new = ('## 人物色调。原来只有 6 个，8 人局会在第 7 个人身上越界崩掉\n'
       '## （live_world._spawn_people 直接 region_tints[i]）。\n'
       '## 现在按需扩展：超出的部分用色相旋转生成，保证任意人数都有独特色。\n'
       'var region_tints = [Color("a3bcba"),Color("ccba97"),Color("96afbc"),Color("b6a8bd"),Color("b49e9b"),Color("a5b7a3")]\n'
       '\n'
       'func tint_for(index:int) -> Color:\n'
       '\twhile region_tints.size() <= index:\n'
       '\t\tvar n:int = region_tints.size()\n'
       '\t\tvar base:Color = region_tints[n % 6]\n'
       '\t\tvar h := fposmod(base.h + 0.137 * float(n), 1.0)\n'
       '\t\tregion_tints.append(Color.from_hsv(h, clampf(base.s * 0.92, 0.05, 0.6), clampf(base.v * 0.98, 0.2, 0.95)))\n'
       '\treturn region_tints[index]')
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("world_view: tint_for added")

# ── live_world：改用 tint_for ──
p2 = pathlib.Path(r"D:\shift-pixel\prototype\live_world.gd")
s2 = p2.read_text(encoding="utf-8")
old2 = "  var tint: Color=region_tints[i].lightened(.13)"
new2 = "  var tint: Color=tint_for(i).lightened(.13)"
assert old2 in s2
s2 = s2.replace(old2, new2, 1)
p2.write_text(s2, encoding="utf-8")
print("live_world: uses tint_for")

# ── world_view 第 151 行同样处理 ──
s = p.read_text(encoding="utf-8")
if "var tint: Color = region_tints[i]" in s:
    s = s.replace("var tint: Color = region_tints[i]", "var tint: Color = tint_for(i)", 1)
    p.write_text(s, encoding="utf-8")
    print("world_view line: uses tint_for")