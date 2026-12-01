extends RefCounted
## Map the saved evidence tree to the existing 3D voxel-root renderer.
## The shape organizes sources; it never encodes diagnosis or a quality score.

const MAX_BRANCH_NODES := 22
const BRANCH_RADIUS := 0.88
const BRANCHES := {
	"experience": {"label": "经历", "dim": 0, "angle": 0.0},
	"behavior": {"label": "行为", "dim": 1, "angle": 2.1},
	"relationship": {"label": "关系", "dim": 2, "angle": -2.1},
}

func _branch_for_label(label: String) -> String:
	if label.begins_with("记忆"):
		return "experience"
	if label.begins_with("情境"):
		return "behavior"
	if label.begins_with("回应") or label.begins_with("制度"):
		return "relationship"
	return ""

func _branch_for_node(node_id: String, by_id: Dictionary, root_id: String) -> String:
	var cursor := node_id
	for _i in range(16):
		if cursor.is_empty() or cursor == root_id or not by_id.has(cursor):
			return ""
		var node: Dictionary = by_id[cursor]
		var branch := _branch_for_label(str(node.get("label", "")))
		if branch != "":
			return branch
		cursor = str(node.get("parent", ""))
	return ""

func _depth_from(node_id: String, by_id: Dictionary, root_id: String) -> int:
	var depth := 0
	var cursor := node_id
	for _i in range(16):
		if cursor.is_empty() or cursor == root_id or not by_id.has(cursor):
			break
		depth += 1
		cursor = str((by_id[cursor] as Dictionary).get("parent", ""))
	return depth

func _kind_for(original_kind: String, branch: String) -> String:
	match original_kind:
		"root": return "crown"
		"group": return "side_root"
		"history", "self": return "hair"
		"relation": return "relation"
		"institution": return "nodule"
		"unknown": return "unknown"
		"source": return "source"
		"limit": return "limit"
		"situation", "observation", "coping": return "hair" if branch != "relationship" else "relation"
		_: return "side_root"

func build(data: Dictionary, open_branch: String = "", selected_id: String = "", expand_sources: bool = false) -> Dictionary:
	var source_nodes: Array = data.get("nodes", [])
	var source_edges: Array = data.get("edges", [])
	var root_id := str(data.get("root", ""))
	var by_id: Dictionary = {}
	for raw in source_nodes:
		var node: Dictionary = raw
		by_id[str(node.get("id", ""))] = node

	var nodes: Array = [{
		"id": "voxel_root", "kind": "crown", "pos": Vector3(0.0, 1.15, 0.0),
		"size": 0.25, "dim": 0, "weight": 1.0, "label": "经历 · 行动 · 关系",
		"source": "当前存档中的多源材料", "confidence": "可见材料，不是诊断",
		"detail": "点击一根主枝查看经历、行为或关系材料。拖动旋转，滚轮缩放。"
	}]
	var links: Array = []
	var branch_root_by_key: Dictionary = {}
	var category_root_by_key: Dictionary = {}
	for key in BRANCHES:
		var spec: Dictionary = BRANCHES[key]
		var angle := float(spec.get("angle", 0.0))
		var pos := Vector3(cos(angle) * BRANCH_RADIUS, 0.72, sin(angle) * BRANCH_RADIUS)
		var id := "branch_" + str(key)
		branch_root_by_key[key] = id
		nodes.append({"id": id, "kind": "main_root", "pos": pos,
			"size": 0.17, "dim": int(spec.get("dim", 0)), "weight": 0.72,
			"label": str(spec.get("label", key)), "branch": str(key),
			"source": "经历图谱的材料分区", "confidence": "分区不代表因果",
			"detail": "再次点击可收起这一枝；选择子块查看记录、来源与边界。"})
		links.append({"a": "voxel_root", "b": id, "type": int(spec.get("dim", 0)), "w": 0.65})

	for raw in source_nodes:
		var node: Dictionary = raw
		if str(node.get("kind", "")) == "group":
			var branch := _branch_for_label(str(node.get("label", "")))
			if branch != "" and not category_root_by_key.has(branch):
				category_root_by_key[branch] = str(node.get("id", ""))

	if BRANCHES.has(open_branch):
		var category_id := str(category_root_by_key.get(open_branch, ""))
		if category_id != "" and by_id.has(category_id):
			var cat: Dictionary = by_id[category_id]
			var dim := int(BRANCHES[open_branch].get("dim", 0))
			var branch_root_id := str(branch_root_by_key[open_branch])
			var angle := float(BRANCHES[open_branch].get("angle", 0.0))
			var branch_pos := Vector3(cos(angle) * BRANCH_RADIUS, 0.72, sin(angle) * BRANCH_RADIUS)
			var category_pos := branch_pos + Vector3(0.0, -0.28, 0.0)
			nodes.append({"id": category_id, "kind": "side_root", "pos": category_pos,
				"size": 0.105, "dim": dim, "weight": 0.65, "label": str(cat.get("label", "材料分支")),
				"source": str(cat.get("source", "")), "confidence": str(cat.get("confidence", "有限材料")),
				"detail": str(cat.get("detail", "")), "branch": open_branch})
			links.append({"a": branch_root_id, "b": category_id, "type": dim, "w": 0.50})
			var included: Array = []
			for raw in source_nodes:
				var node: Dictionary = raw
				var id := str(node.get("id", ""))
				if id == category_id or id == root_id:
					continue
				if _branch_for_node(id, by_id, root_id) == open_branch:
					included.append(id)
			if included.size() > MAX_BRANCH_NODES:
				included = included.slice(0, MAX_BRANCH_NODES)
			var sibling_counts: Dictionary = {}
			var sibling_indices: Dictionary = {}
			for id in included:
				var node: Dictionary = by_id[id]
				var parent := str(node.get("parent", ""))
				if not sibling_counts.has(parent):
					sibling_counts[parent] = 0
					sibling_indices[parent] = {}
				var indices: Dictionary = sibling_indices[parent]
				indices[id] = int(sibling_counts[parent])
				sibling_counts[parent] = int(sibling_counts[parent]) + 1
			for id in included:
				var node: Dictionary = by_id[id]
				var depth := _depth_from(id, by_id, root_id)
				var parent := str(node.get("parent", ""))
				var count := int(sibling_counts.get(parent, 1))
				var index := int((sibling_indices.get(parent, {}) as Dictionary).get(id, 0))
				var side := (float(index) - float(count - 1) * 0.5) * 0.16
				var direction := Vector3(cos(angle), 0.0, sin(angle))
				var perpendicular := Vector3(-direction.z, 0.0, direction.x)
				var pos := category_pos + direction * (0.16 * float(depth)) + perpendicular * side + Vector3(0.0, -0.18 * float(depth), 0.0)
				var meta: Dictionary = node.duplicate(true)
				meta["kind"] = _kind_for(str(node.get("kind", "")), open_branch)
				meta["pos"] = pos
				meta["size"] = 0.058 if depth > 2 else 0.072
				meta["dim"] = dim
				meta["weight"] = 0.48
				meta["branch"] = open_branch
				nodes.append(meta)
				var link_parent := parent if parent == category_id or included.has(parent) else category_id
				links.append({"a": link_parent, "b": id, "type": dim, "w": 0.32})
			if expand_sources and by_id.has(selected_id):
				var selected_node: Dictionary = by_id[selected_id]
				var selected_pos := Vector3.ZERO
				for made in nodes:
					if str((made as Dictionary).get("id", "")) == selected_id:
						selected_pos = (made as Dictionary).get("pos", Vector3.ZERO)
						break
				for part in ["source", "limit"]:
					var child_id: String = selected_id + "__" + part
					var child_label := "材料来源" if part == "source" else "解释边界"
					var child_detail := str(selected_node.get("source", "")) if part == "source" else ("来源：%s\n证据状态：%s\n%s" % [str(selected_node.get("source", "")), str(selected_node.get("confidence", "未知")), str(selected_node.get("detail", "未知不被补全。"))])
					var offset := Vector3(0.16, -0.06, 0.12) if part == "source" else Vector3(-0.16, -0.06, -0.12)
					nodes.append({"id": child_id, "kind": part, "pos": selected_pos + offset,
						"size": 0.05, "dim": dim, "weight": 0.5, "label": child_label,
						"source": str(selected_node.get("source", "")), "confidence": str(selected_node.get("confidence", "")),
						"detail": child_detail, "parent": selected_id, "branch": open_branch})
					links.append({"a": selected_id, "b": child_id, "type": dim, "w": 0.28})
	return {"nodes": nodes, "links": links, "stats": {"layout": "experience-voxel-v1", "branch": open_branch, "node_count": nodes.size()}}
