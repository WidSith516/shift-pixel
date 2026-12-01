import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\entry_ui_probe.gd")
s = p.read_text(encoding="utf-8")

# 角色改成骨骼方案后，last_stats 里没有 surface_cells，只有 cells；
# 判据改成"骨骼块数 + 体素总数"，两条路径（rig / 纯体素）都能过。
old = '''	check(int(stats.get("surface_cells", 0)) > 100, "avatar_voxel_cells:%d" % int(stats.get("surface_cells", 0)))'''
new = '''	var cell_count := int(stats.get("surface_cells", stats.get("cells", 0)))
	check(cell_count > 100, "avatar_voxel_cells:%d" % cell_count)
	if stats.has("bones"):
		check(int(stats.get("bones", 0)) >= 17, "avatar_rig_bones:%d" % int(stats.get("bones", 0)))'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("entry_ui_probe updated for rig path")