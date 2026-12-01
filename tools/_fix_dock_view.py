import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\game_shell.gd")
s = p.read_text(encoding="utf-8")

# 房间归属以 board.zone（意图）为准；actor_positions 是世界坐标，不能当房间 id 用。
old = ''' var res:Array=[]
 for p in sim.state.residents:
  var pid:=str(p.id)
  var pos:=str(sim.state.get("actor_positions",{}).get(pid,""))
  var task:=str((board.get(pid,{}) as Dictionary).get("task",""))
  res.append({"id":pid,"name":str(p.name),"role":str(p.role),
   "role_short":str(p.role).split("_")[0],
   "room":_zone_name(pos) if pos!="" else "—",
   "status":("死亡" if bool(p.dead) else ("病" if bool(p.get("sick",false)) else task)),
   "fatigue":int(p.fatigue),"trust":int(p.trust),
   "sick":bool(p.get("sick",false)),"dead":bool(p.dead)})
 var counts:={}
 for p in sim.state.residents:
  var zid:=str(sim.state.get("actor_positions",{}).get(str(p.id),""))
  if zid!="":counts[zid]=int(counts.get(zid,0))+1'''
new = ''' var res:Array=[]
 var counts:={}
 for p in sim.state.residents:
  var pid:=str(p.id)
  var row:Dictionary=board.get(pid,{})
  var zid:=str(row.get("zone",""))
  var task:=str(row.get("task",""))
  if zid!="":counts[zid]=int(counts.get(zid,0))+1
  res.append({"id":pid,"name":str(p.name),"role":str(p.role),
   "role_short":str(p.role).split("_")[0],
   "room":_zone_name(zid) if zid!="" else "—",
   "status":("死亡" if bool(p.dead) else ("病" if bool(p.get("sick",false)) else task)),
   "fatigue":int(p.fatigue),"trust":int(p.trust),
   "sick":bool(p.get("sick",false)),"dead":bool(p.dead)})'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("dock view counts from board.zone")