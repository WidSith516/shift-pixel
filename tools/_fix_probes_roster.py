import pathlib

# ── 1. entry_ui_probe：creator 的预览根因体素模式而变了结构 ──
p = pathlib.Path(r"D:\shift-pixel\prototype\tests\entry_ui_probe.gd")
s = p.read_text(encoding="utf-8")
old = '''	check(creator._avatar_builder != null, "creator_has_avatar_builder")
	var mesh_count := 0
	for c in creator._avatar_builder.get_child(0).get_children() if creator._avatar_builder.get_child_count() > 0 else []:
		if c is MeshInstance3D:
			mesh_count += 1
	check(mesh_count > 8, "avatar_has_multiple_voxels:%d" % mesh_count)'''
new = '''	check(creator._avatar_builder != null, "creator_has_avatar_builder")
	# 角色已改为细体素管线：不再是几十个 BoxMesh，而是 1 个 MultiMesh。
	# 因此判据从"网格节点数"改为"体素格数 + MultiMesh 存在"。
	var builder = creator._avatar_builder
	var stats: Dictionary = builder.last_stats if builder != null else {}
	check(not stats.is_empty(), "avatar_builder_stats_present")
	check(int(stats.get("surface_cells", 0)) > 100, "avatar_voxel_cells:%d" % int(stats.get("surface_cells", 0)))
	var mm := 0
	var bx := 0
	if builder != null:
		var parts_root = builder.get_node_or_null("Parts")
		if parts_root != null:
			mm = _count_kind(parts_root, true)
			bx = _count_kind(parts_root, false)
	check(mm >= 1, "avatar_has_multimesh:%d" % mm)
	check(bx == 0, "avatar_no_legacy_boxes:%d" % bx)'''
assert old in s, "avatar block not found"
s = s.replace(old, new, 1)

# 追加两个静态计数辅助（放在文件末尾）
s = s.rstrip() + '''


func _count_kind(node: Node, want_multimesh: bool) -> int:
	var n := 0
	if want_multimesh and node is MultiMeshInstance3D:
		n += 1
	if (not want_multimesh) and node is MeshInstance3D and not (node is MultiMeshInstance3D):
		if (node as MeshInstance3D).mesh is BoxMesh:
			n += 1
	for c in node.get_children():
		n += _count_kind(c, want_multimesh)
	return n
'''
p.write_text(s, encoding="utf-8")
print("entry_ui_probe updated")

# ── 2. moss_audit_probe：人数不再固定 6 ──
p2 = pathlib.Path(r"D:\shift-pixel\prototype\tests\moss_audit_probe.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace('	var n = sim.audit.records.size()\n	check(n == 6, "six_records_written:%d" % n)',
                '	var n = sim.audit.records.size()\n'
                '	# 人数由配置决定（默认 8），审计记录数应等于人数，而不是写死 6。\n'
                '	var pop: int = sim.state.residents.size()\n'
                '	check(n == pop, "records_per_segment:%d/%d" % [n, pop])', 1)
s2 = s2.replace('check(int(s.records) == 6, "summary_records")',
                'check(int(s.records) == pop, "summary_records:%d" % int(s.records))', 1)
s2 = s2.replace('check(sim.audit.records.size() == 12, "records_accumulate:%d" % sim.audit.records.size())',
                'check(sim.audit.records.size() == pop * 2, "records_accumulate:%d" % sim.audit.records.size())', 1)
p2.write_text(s2, encoding="utf-8")
print("moss_audit_probe updated")