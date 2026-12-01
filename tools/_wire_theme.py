import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
lines = p.read_text(encoding="utf-8").splitlines()

def find(pred, start=0):
    for i in range(start, len(lines)):
        if pred(lines[i]):
            return i
    return -1

# ── 1. _theme() 改为委托 UITheme（消除双主题）──
t0 = find(lambda l: l.startswith("func _theme()"))
assert t0 > 0
t1 = find(lambda l: l.startswith("func _style("), t0)
assert t1 > t0

new_theme = '''func _theme() -> void:
 # 统一走 UITheme：字体、字号、行距、内衬全部来自
 # prototype/data/maker_tokens.json（Maker dev-kit 抽调，带 SHA256 可复核）。
 # 原来这里自建 SystemFont 主题，和 ui_theme.gd 是两套，谁后设谁赢，
 # 结果每个界面长得不一样，中文在某些机器上还会掉成方块。
 var built: Theme = THEME.build()
 theme = built
'''.splitlines()
lines[t0:t1] = new_theme
print("theme replaced", t0, t1)

# ── 2. 常量表补 THEME ──
c = find(lambda l: l.startswith("const GUIDE="))
assert c > 0
lines.insert(c, 'const THEME=preload("res://ui_theme.gd")')
print("THEME const added at", c)

# ── 3. 布局间距改用令牌 ──
def sub(old, new, label):
    global lines
    for i, l in enumerate(lines):
        if old in l:
            lines[i] = l.replace(old, new)
            print("layout:", label, "line", i + 1)
            return True
    print("MISS:", label)
    return False

sub('margin.add_theme_constant_override("margin_"+side,12)', 'margin.add_theme_constant_override("margin_"+side,THEME.space("md"))', "outer margin")
sub('root_column.add_theme_constant_override("separation",10)', 'root_column.add_theme_constant_override("separation",THEME.space("sm"))', "root separation")
sub('middle.add_theme_constant_override("separation",10)', 'middle.add_theme_constant_override("separation",THEME.space("sm"))', "middle separation")
sub('box.add_theme_constant_override("separation",8)', 'box.add_theme_constant_override("separation",THEME.space("sm"))', "frame separation")
sub('cards.add_theme_constant_override("separation",5)', 'cards.add_theme_constant_override("separation",THEME.space("xs"))', "cards gap")
sub('row.add_theme_constant_override("separation",8)', 'row.add_theme_constant_override("separation",THEME.space("sm"))', "timebar row")

p.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("done, lines:", len(lines))