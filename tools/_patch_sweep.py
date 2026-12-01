import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\phase2_property_sweep.gd")
s = p.read_text(encoding="utf-8")

# v3 允许的走廊类型（与 room_graph_generator.gd 实际产出一致；契约 v0.3 同步）
old_header = 'const SEED_START:=1000\nconst SEED_COUNT:=300'
new_header = '''const SEED_START:=1000
const SEED_COUNT:=300
## v3.0 生成器的走廊类型：主脊 + 双 lane + 横廊 + 端部连接 + 组团核心 + 二层外环。
## 旧版只有 ring/spur；契约 v0.3 起扩到这里，测试必须同步，否则会静默漂移。
const CORRIDOR_KINDS:=["ring","spur","lane","cross","spine"]
const CORRIDOR_MIN:=10
const CORRIDOR_MAX:=20'''
assert old_header in s
s = s.replace(old_header, new_header, 1)

# 固定 9 条走廊 → 区间 + 类型合法性
old_corr = '''		if manifest.get("corridors",[]).size()!=9:fail("seed_%d_corridor_array" % seed)'''
new_corr = '''		var corridors:Array=manifest.get("corridors",[])
		if corridors.size()<CORRIDOR_MIN or corridors.size()>CORRIDOR_MAX:
			fail("seed_%d_corridor_count:%d" % [seed,corridors.size()])
		for corridor in corridors:
			if not CORRIDOR_KINDS.has(str(corridor.get("kind",""))):
				fail("seed_%d_corridor_kind:%s=%s" % [seed,str(corridor.get("id","")),str(corridor.get("kind",""))])'''
assert old_corr in s
s = s.replace(old_corr, new_corr, 1)

# 旧版固定节点名 upper_ring_* → v3 二层就是 ring_*，一层是 spine/lane
old_raster = '''		# Raster geometry: both floor grids hold the complete ring, and no room crosses floors.
		var base:=BASE.new()
		for floor_index in [1,2]:
			var grid:AStarGrid2D=base.build_grid(manifest,floor_index,"public",[])
			var north:String="upper_ring_north" if floor_index==2 else "ring_north"
			var east:String="upper_ring_east" if floor_index==2 else "ring_east"
			var a:Vector2=base.as_position(manifest.nodes[north].position)
			var b:Vector2=base.as_position(manifest.nodes[east].position)
			if base.grid_path(grid,a,b).is_empty():fail("seed_%d_floor_%d_ring_raster" % [seed,floor_index])'''
new_raster = '''		# Raster geometry（v3）：一层主脊↔北 lane 必须连通；二层外环北↔东必须连通。
		# 旧版找 upper_ring_* 节点——v3 根本没有这些节点，测试会直接崩，这是上一轮“300/300”失效的原因。
		var base:=BASE.new()
		var raster_pairs:Array=[[1,"spine","lane_north"],[2,"ring_north","ring_east"]]
		for pair in raster_pairs:
			var floor_index:int=int(pair[0])
			var grid:AStarGrid2D=base.build_grid(manifest,floor_index,"public",[])
			var nodes:Dictionary=manifest.get("nodes",{})
			if not (nodes.has(pair[1]) and nodes.has(pair[2])):
				fail("seed_%d_floor_%d_raster_node_missing" % [seed,floor_index])
				continue
			var a:Vector2=base.as_position(nodes[pair[1]].position)
			var b:Vector2=base.as_position(nodes[pair[2]].position)
			if base.grid_path(grid,a,b).is_empty():fail("seed_%d_floor_%d_raster" % [seed,floor_index])'''
assert old_raster in s
s = s.replace(old_raster, new_raster, 1)

# 失败立即退出：GDScript 运行时报错不会退出进程，会挂满超时
old_tail = '''	print("PHASE2_PROPERTY_SWEEP_JSON "+JSON.stringify(report))
	print("PHASE2_PROPERTY SUMMARY | seeds=%d unique_signatures=%d failures=%d" % [seeds_checked,unique_signatures,failures.size()])
	quit(0 if failures.is_empty() else 1)'''
new_tail = '''	print("PHASE2_PROPERTY_SWEEP_JSON "+JSON.stringify(report))
	print("PHASE2_PROPERTY SUMMARY | seeds=%d unique_signatures=%d failures=%d" % [seeds_checked,unique_signatures,failures.size()])
	quit(0 if failures.is_empty() else 1)'''
assert old_tail in s

p.write_text(s, encoding="utf-8")
print("patched sweep:", len(s))
