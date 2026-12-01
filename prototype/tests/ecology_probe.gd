extends SceneTree
const SIM=preload("res://sim.gd")
const ECO=preload("res://ecology_runtime.gd")
func _initialize():
 var s=SIM.new();s.new_game(177162)
 var e=ECO.new();e.setup(s)
 e.observed.connect(func(x):print("EVENT ",x.time," ",x.kind," ",x.text))
 print("errors ",e.begin(s.default_board()))
 for i in range(660):e.advance(.05)
 for id in e.actors:print(id," -> ",e.actors[id].status," completed=",e.actors[id].done," moved=",e.actors[id].distance," position=",e.actors[id].position)
 print("TURN ",s.state.turn," frames ",e.frames.size()," events ",e.events.size()," graph ",s.evidence_graph_for("lin").nodes.size())
 quit()
