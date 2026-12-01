extends Control
signal node_selected(node: Dictionary)
var graph_data: Dictionary={}
var positions: Dictionary={}
var hit_rects: Dictionary={}
var theme_colors={"history":Color("b796b5"),"self":Color("89c3ad"),"situation":Color("d3b875"),"observation":Color("75a9bb"),"coping":Color("94bf91"),"relation":Color("ce936e"),"institution":Color("8893ae"),"unknown":Color("abb1b0")}
var selected: String=""
var base_size=Vector2(1000,600)
func _ready() -> void:
 custom_minimum_size=Vector2(650,430)
 mouse_filter=Control.MOUSE_FILTER_STOP
func set_graph(data: Dictionary) -> void:
 graph_data=data.duplicate(true)
 _layout_nodes()
 queue_redraw()
func _layout_nodes() -> void:
 positions.clear();hit_rects.clear()
 var groups={}
 var order=["history","self","situation","observation","coping","relation","institution","unknown"]
 for k in order:groups[k]=[]
 for n in graph_data.get("nodes",[]): groups.get(str(n.kind),groups.unknown).append(n)
 for n in graph_data.get("nodes",[]):
  var kind=str(n.kind)
  var idx=groups[kind].find(n)
  var count=groups[kind].size()
  var x=.1
  match kind:
   "history","self":x=.12
   "situation":x=.31 if str(n.id).begins_with("context") else .34
   "observation":x=.48
   "coping":x=.63
   "relation","institution":x=.82
   "unknown":x=.51
  var y=.13+float(idx+1)/(float(count)+1.0)*.71
  if kind=="unknown":y=.91
  positions[str(n.id)]=Vector2(x*base_size.x,y*base_size.y)
func _draw() -> void:
 draw_rect(Rect2(Vector2.ZERO,size),Color("111a20"))
 if graph_data.is_empty():return
 var scale=Vector2(size.x/base_size.x,size.y/base_size.y)
 for e in graph_data.get("edges",[]):
  if not positions.has(str(e.from)) or not positions.has(str(e.to)):continue
  var a: Vector2=positions[str(e.from)]*scale
  var b: Vector2=positions[str(e.to)]*scale
  var color=Color("799093") if str(e.state).contains("现场") or str(e.state).contains("来源") else Color("a58f78")
  var start=a+Vector2(66,22)
  var finish=b+Vector2(-66,22)
  var diff=finish-start
  var segments=maxi(1,int(diff.length()/12))
  for j in range(segments):
   if str(e.state).contains("推断") or str(e.state).contains("未知") or str(e.state).contains("假说"):
    if j%2==1:continue
   var f0=float(j)/segments
   var f1=float(j+1)/segments
   draw_line(start+diff*f0,start+diff*f1,color,2.0,true)
  var direction=diff.normalized()
  var perp=Vector2(-direction.y,direction.x)
  draw_line(finish,finish-direction*9+perp*5,color,2.0)
  draw_line(finish,finish-direction*9-perp*5,color,2.0)
 var fs=clampi(int(minf(size.x/42,18)),12,18)
 for n in graph_data.get("nodes",[]):
  var id=str(n.id)
  var p: Vector2=positions[id]*scale
  var color: Color=theme_colors.get(str(n.kind),Color.WHITE)
  var box=Rect2(p-Vector2(66,25),Vector2(132,50))
  hit_rects[id]=box
  var fill=color
  fill.a=.18 if id!=selected else .34
  draw_rect(box,fill,true,6.0)
  draw_rect(box,color if id!=selected else Color.WHITE,false,2.0,6.0)
  var prefix={"history":"H","self":"S","situation":"C","observation":"O","coping":"R","relation":"↔","institution":"§","unknown":"?"}.get(str(n.kind),"·")
  draw_string(ThemeDB.fallback_font,box.position+Vector2(8,19),prefix, HORIZONTAL_ALIGNMENT_LEFT,-1,fs,color)
  draw_string(ThemeDB.fallback_font,box.position+Vector2(27,19),str(n.label).left(12),HORIZONTAL_ALIGNMENT_LEFT,100,fs,Color("ece9df"))
  draw_string(ThemeDB.fallback_font,box.position+Vector2(8,40),str(n.confidence).left(17),HORIZONTAL_ALIGNMENT_LEFT,120,fs-3,Color("aebbb9"))
 draw_string(ThemeDB.fallback_font,Vector2(12,22),"经历 → 情境/现场 → 可变回应 → 关系 / 制度 → 下一段条件（回环）",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("c3d0c9"))
 draw_string(ThemeDB.fallback_font,Vector2(12,size.y-12),"虚线 = 推断/待核；符号/字母与颜色共同区分类别 · 节点均可选",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("aab9b7"))
func _gui_input(event: InputEvent) -> void:
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
  for n in graph_data.get("nodes",[]):
   var id=str(n.id)
   if hit_rects.get(id,Rect2()).has_point(event.position):
    selected=id
    node_selected.emit(n)
    queue_redraw()
    accept_event()
    return
