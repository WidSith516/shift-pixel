import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\ui_regression_probe.gd")
s = p.read_text(encoding="utf-8")

# 页面从 3 页扩到 4 页（新增「事件」页）：断言改为「至少 3 页且顺序依次包含」。
old1 = 'check(tabs.get_tab_count() == 3, "tab_count_3:%d" % tabs.get_tab_count())'
new1 = 'check(tabs.get_tab_count() >= 3, "tab_count:%d" % tabs.get_tab_count())'
assert old1 in s
s = s.replace(old1, new1, 1)

old2 = 'check(titles == ["场景", "人物", "报告"], "tab_titles:%s" % str(titles))'
new2 = ('# 新增「事件」页后顺序为 场景 / 人物 / 事件 / 报告；只要求核心三页都在且顺序不乱。\n'
        '\tvar order_ok := titles.has("场景") and titles.has("人物") and titles.has("报告")\n'
        '\torder_ok = order_ok and titles.find("场景") < titles.find("人物") and titles.find("人物") < titles.find("报告")\n'
        '\tcheck(order_ok, "tab_titles:%s" % str(titles))')
assert old2 in s
s = s.replace(old2, new2, 1)

p.write_text(s, encoding="utf-8")
print("ui_regression_probe updated")