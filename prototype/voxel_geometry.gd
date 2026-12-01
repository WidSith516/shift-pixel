extends RefCounted
# Unit voxel cube with authored flat bevel strips. One shared template is scaled
# by MultiMesh transforms; not a destructible volume or a .vox importer.
static func create(bevel: float = 0.035) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer = 0.5
	var inner = outer-clampf(bevel,0.0,0.15)
	for axis in range(3):
		var u=(axis+1)%3
		var v=(axis+2)%3
		for sign_value in [-1.0,1.0]:
			var n=Vector3.ZERO
			n[axis]=sign_value
			var q=[]
			for coords in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
				var p=Vector3.ZERO
				p[axis]=outer*sign_value
				p[u]=coords.x*inner
				p[v]=coords.y*inner
				q.append(p)
			_quad(st,q,n)
	for free_axis in range(3):
		var a=(free_axis+1)%3
		var b=(free_axis+2)%3
		for sa in [-1.0,1.0]:
			for sb in [-1.0,1.0]:
				var q=[]
				for c in [Vector2(-1,0),Vector2(1,0),Vector2(1,1),Vector2(-1,1)]:
					var p=Vector3.ZERO
					p[free_axis]=c.x*inner
					p[a]=(outer if c.y==0 else inner)*sa
					p[b]=(inner if c.y==0 else outer)*sb
					q.append(p)
				var n=Vector3.ZERO
				n[a]=sa
				n[b]=sb
				_quad(st,q,n.normalized())
	for sx in [-1.0,1.0]:
		for sy in [-1.0,1.0]:
			for sz in [-1.0,1.0]:
				var signs=Vector3(sx,sy,sz)
				_triangle(st,Vector3(outer*sx,inner*sy,inner*sz),Vector3(inner*sx,outer*sy,inner*sz),Vector3(inner*sx,inner*sy,outer*sz),signs.normalized())
	return st.commit()

static func _quad(st: SurfaceTool,q: Array,n: Vector3) -> void:
	_triangle(st,q[0],q[1],q[2],n)
	_triangle(st,q[0],q[2],q[3],n)

static func _triangle(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,n: Vector3) -> void:
	# Godot front-face winding is clockwise.
	if (b-a).cross(c-a).dot(n)>0:
		var temp=b
		b=c
		c=temp
	for p in [a,b,c]:
		st.set_normal(n)
		st.set_uv(Vector2(p.x+p.z,p.y+p.z))
		st.add_vertex(p)
