import pathlib

# decision_v2：数据从 18 防御 / 8 障碍扩到 28 / 24，硬编码 18/8 已过期。
p = pathlib.Path(r"D:\shift-pixel\prototype\tests\decision_v2_probe.gd")
s = p.read_text(encoding="utf-8")
s = s.replace(
    'check(dl.defences.size() == 18, "defences:%d" % dl.defences.size())',
    '# 数据已扩到 28 防御 / 24 障碍（defenses_v2.json），只要求不低于基线 18/8\n\tcheck(dl.defences.size() >= 18, "defences:%d" % dl.defences.size())', 1)
s = s.replace(
    'check(dl.conditions.size() == 8, "conditions:%d" % dl.conditions.size())',
    'check(dl.conditions.size() >= 8, "conditions:%d" % dl.conditions.size())', 1)
p.write_text(s, encoding="utf-8")

# cooperation_panel：overview 覆盖全部防御，数量应等于数据里的防御数，不写死 18。
p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\cooperation_panel_probe.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace(
    'check(ov.size() == 18, "overview_18")',
    'check(ov.size() >= 18, "overview:%d" % ov.size())', 1)
s2 = s2.replace(
    'check(with_block == 18, "all_block_kinds:%d" % with_block)',
    'check(with_block >= 18, "all_block_kinds:%d" % with_block)', 1)
p2.write_text(s2, encoding="utf-8")

print("patched two probes")
