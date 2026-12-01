extends Control
# Recursive evidence-tree geometry. Containment, source claims and speculative
# feedback links are explicitly different. No trait axes or clinical scores.
signal selected_node(node: Dictionary)
signal expanded_node(node: Dictionary)
var nodes: Array = []
var edges: Array = []
var by_id: Dictionary = {}
var children: Dictionary = {}
var positions: Dictionary = {}
var hits: Dictionary = {}
var opened: Dictionary = {}
var source_open: Dictionary = {}
var chosen: String = ""
var root_id: String = ""
var magnify: float = 1.0
var pan: Vector2 = Vector2.ZERO
var dragging: bool = false
var font: Font
var world_height: float = 620.0
var max_depth: int = 1
const INK = {"root":Color("e4d4b0"),"group":Color("9db7b3"),"self":Color("9ecdb5"),"history":Color("c2a7cb"),"situation":Color("ddba86"),"observation":Color("89b9d1"),"coping":Color("bdcb97"),"relation":Color("dbab8b"),"institution":Color("a8b1d0"),"unknown":Color("92a4a8"),"source":Color("9cc4b4"),"limit":Color("c2ab8e")}
const ICON = {"root":"◈","group":"＋","self":"S","history":"H","situation":"C","observation":"O","coping":"R","relation":"↔","institution":"§","unknown":"?","source":"据","limit":"界"}

func _ready() -> void:
    custom_minimum_size = Vector2(630, 420)
    clip_contents = true
    mouse_filter = Control.MOUSE_FILTER_STOP
    focus_mode = Control.FOCUS_ALL
    var system_font = SystemFont.new()
    system_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
    font = system_font
    resized.connect(queue_redraw)

func set_data(data: Dictionary) -> void:
    nodes = data.get("nodes", []).duplicate(true)
    edges = data.get("edges", []).duplicate(true)
    root_id = str(data.get("root", ""))
    by_id.clear()
    children.clear()
    opened.clear()
    source_open.clear()
    pan = Vector2.ZERO
    magnify = 1.0
    chosen = ""
    for n in nodes:
        by_id[str(n.id)] = n
        children[str(n.id)] = []
    for n in nodes:
        var parent = str(n.get("parent", ""))
        if children.has(parent):
            children[parent].append(str(n.id))
    opened[root_id] = true
    # The initial silhouette is a trunk and four experience boughs, not a spider
    # chart; additional experiences/observations unfold on demand.
    for id in children.get(root_id, []):
        opened[id] = true
    _layout()
    queue_redraw()

func _visible_ids(id: String, out: Array, depth: int = 0) -> void:
    if depth > 12 or not by_id.has(id): return
    out.append(id)
    if opened.get(id, false):
        for child in children.get(id, []):
            _visible_ids(child, out, depth + 1)

func all_visible() -> Array:
    var ids: Array = []
    _visible_ids(root_id, ids)
    var result: Array = []
    for id in ids:
        result.append(by_id[id])
        if source_open.get(id, false):
            result.append_array(_leaves(by_id[id]))
    return result

func _weight(id: String, depth: int = 0) -> float:
    if depth > 12 or not opened.get(id, false) or children.get(id, []).is_empty():
        return 1.0
    var amount = 0.0
    for child in children[id]:
        amount += _weight(child, depth + 1)
    return maxf(1.0, amount)

func _place(id: String, start: float, end: float, depth: int) -> void:
    if depth > 12: return
    max_depth = maxi(depth, max_depth)
    positions[id] = Vector2(40 + depth * 200.0, (start + end) * 0.5)
    if not opened.get(id, false): return
    var total = _weight(id)
    var cursor = start
    for child in children.get(id, []):
        var height = (end - start) * _weight(child) / total
        _place(child, cursor, cursor + height, depth + 1)
        cursor += height

func _layout() -> void:
    positions.clear()
    max_depth = 1
    world_height = maxf(540.0, _weight(root_id) * 66.0)
    _place(root_id, 35.0, world_height - 35.0, 0)

func _coord(v: Vector2) -> Vector2:
    var width = 60.0 + (max_depth + 1) * 200.0
    var fitted = minf((size.x - 26.0) / width, (size.y - 72.0) / world_height)
    var scale_value = maxf(0.65, fitted) * magnify
    return Vector2(12, 34) + v * scale_value + pan

func _color(n: Dictionary) -> Color:
    if n.kind == "group":
        var label = str(n.label)
        if label.begins_with("记忆"): return INK.history
        if label.begins_with("情境"): return INK.observation
        if label.begins_with("回应"): return INK.coping
        return INK.institution
    return INK.get(str(n.kind), Color.WHITE)

func _bough(a: Vector2, b: Vector2, color: Color, width: float = 1.5, dashed: bool = false) -> void:
    # Recurring curving branch motif at every level, always attached to data.
    var curve = Curve2D.new()
    var dx = maxf(18.0, absf(b.x-a.x) * 0.46)
    curve.add_point(a, Vector2.ZERO, Vector2(dx, 0))
    curve.add_point(b, Vector2(-dx, 0), Vector2.ZERO)
    var points = curve.get_baked_points()
    if not dashed:
        draw_polyline(points, color, width, true)
    else:
        for i in range(1, points.size()):
            if int(i/3) % 2 == 0:
                draw_line(points[i-1], points[i], color, width, true)

func _draw() -> void:
    if font == null: return
    draw_rect(Rect2(Vector2.ZERO, size), Color("101b23"))
    for x in range(0, int(size.x), 42):
        draw_line(Vector2(x, 0), Vector2(x, size.y), Color("192a32"), 1)
    for y in range(0, int(size.y), 42):
        draw_line(Vector2(0, y), Vector2(size.x, y), Color("192a32"), 1)
    hits.clear()
    if nodes.is_empty(): return
    draw_string(font, Vector2(18, 24), "经验的分支 / 递归展开材料，不测量人格", HORIZONTAL_ALIGNMENT_LEFT, size.x-36, 15, Color("d1d9c9"))
    var visible: Array = []
    _visible_ids(root_id, visible)
    # Solid boughs mean containment in the evidence tree, not causation.
    for id in visible:
        var n: Dictionary = by_id[id]
        var parent = str(n.get("parent", ""))
        if positions.has(parent):
            var ink: Color = _color(n)
            ink.a = 0.7
            _bough(_coord(positions[parent]), _coord(positions[id]), ink, 3.0 if n.kind == "group" else 1.7)
    # Show only the relevant hypothesis links, preventing a spaghetti graph.
    for e in edges:
        var from_id = str(e.from)
        var to_id = str(e.to)
        if from_id != chosen and to_id != chosen: continue
        if not visible.has(from_id) or not visible.has(to_id): continue
        var a = _coord(positions[from_id])
        var b = _coord(positions[to_id])
        var bow = minf(size.y-42.0, maxf(a.y,b.y)+35.0)
        var curve = PackedVector2Array([a,a+Vector2(18,18),Vector2((a.x+b.x)*.5,bow),b])
        for i in range(1,curve.size()):
            _bough(curve[i-1],curve[i],Color("d1ac78"),1.3,true)
    for id in visible:
        var n: Dictionary = by_id[id]
        var p = _coord(positions[id])
        _node(n, p)
        if source_open.get(id, false):
            var branch_idx = 0
            for leaf in _leaves(n):
                var end = p + Vector2(160, -44 if branch_idx == 0 else 44)
                _bough(p, end, INK.source if branch_idx == 0 else INK.limit, 1.5)
                _node(leaf, end, true)
                branch_idx += 1
    draw_rect(Rect2(0,size.y-35,size.x,35),Color("101b23"))
    draw_string(font,Vector2(15,size.y-14),"实线＝材料层级   虚线＝待检验联系   双击 / Enter 展开   滚轮缩放 / 右键平移",HORIZONTAL_ALIGNMENT_LEFT,size.x-30,12,Color("a8b9b0"))

func _node(n: Dictionary, p: Vector2, leaf: bool = false) -> void:
    var id = str(n.id)
    var ink: Color = _color(n)
    var rect = Rect2(p+Vector2(9,-19),Vector2(144,42))
    var background = Color("20343c") if id==chosen else Color("152831")
    if id == chosen:
        draw_rect(rect.grow(2), Color("cebd90"), false, 1.5)
    draw_rect(rect, background)
    draw_line(rect.position,rect.position+Vector2(0,rect.size.y),ink,2.5)
    var icon = str(ICON.get(str(n.kind), "·"))
    if n.kind == "group": icon = "−" if opened.get(id,false) else "+"
    draw_circle(p, 5.0 if leaf else 7.0, ink)
    draw_string(font,rect.position+Vector2(6,16),icon+" "+str(n.label),HORIZONTAL_ALIGNMENT_LEFT,132,12,ink)
    var hint = str(n.confidence)
    var descendants: Array = children.get(id,[])
    if not descendants.is_empty():
        hint = str(descendants.size())+"条分支 · "+("收起" if opened.get(id,false) else "展开")
    draw_string(font,rect.position+Vector2(6,34),hint,HORIZONTAL_ALIGNMENT_LEFT,132,10,Color("a6b6b3"))
    hits[id] = rect.merge(Rect2(p-Vector2(12,12),Vector2(24,24)))

func _leaves(n: Dictionary) -> Array:
    return [
        {"id":str(n.id)+"/source","kind":"source","label":"材料来源","source":n.source,"confidence":n.confidence,"detail":str(n.source)+"\n\n"+str(n.detail),"leaf":true},
        {"id":str(n.id)+"/limit","kind":"limit","label":"解释的边界","source":"来源阅读与解释约束","confidence":"未知不被补全","detail":"来源："+str(n.source)+"\n证据状态："+str(n.confidence)+"\n时序和共同出现不等于唯一因果。角色回应不等于诊断或固定性格。","leaf":true}
    ]

func choose(id: String, expand: bool = false) -> void:
    var n: Dictionary = by_id.get(id,{})
    if n.is_empty():
        for candidate in all_visible():
            if str(candidate.id)==id: n=candidate
    if n.is_empty(): return
    chosen = id
    # Text navigation may select a currently collapsed leaf: reveal ancestors.
    var parent = str(n.get("parent",""))
    for i in range(12):
        if parent.is_empty(): break
        opened[parent] = true
        parent = str(by_id.get(parent,{}).get("parent",""))
    if expand and not n.get("leaf",false):
        if not children.get(id,[]).is_empty():
            opened[id] = not bool(opened.get(id,false))
        else:
            source_open[id] = not bool(source_open.get(id,false))
        expanded_node.emit(n)
    _layout()
    selected_node.emit(n)
    queue_redraw()

func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        if event.button_index==MOUSE_BUTTON_RIGHT: dragging=event.pressed
        if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:
            magnify=minf(2.8,magnify+.1); queue_redraw(); accept_event()
        if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
            magnify=maxf(.6,magnify-.1); queue_redraw(); accept_event()
        if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
            grab_focus()
            var ids=hits.keys()
            ids.reverse()
            for id in ids:
                if hits[id].has_point(event.position):
                    choose(id,event.double_click);accept_event();return
    if event is InputEventMouseMotion and dragging:
        pan+=event.relative;queue_redraw();accept_event()
    if event is InputEventKey and event.pressed:
        var visible=all_visible()
        if visible.is_empty():return
        var index=0
        for i in range(visible.size()):
            if str(visible[i].id)==chosen:index=i
        if event.keycode in [KEY_RIGHT,KEY_DOWN,KEY_TAB]:choose(str(visible[(index+1)%visible.size()].id));accept_event()
        if event.keycode in [KEY_LEFT,KEY_UP]:choose(str(visible[(index-1+visible.size())%visible.size()].id));accept_event()
        if event.keycode in [KEY_ENTER,KEY_SPACE] and not chosen.is_empty():choose(chosen,true);accept_event()
