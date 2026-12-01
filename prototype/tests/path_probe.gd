extends SceneTree
const H=preload("res://habitat_layout.gd")
func _initialize():
 var h=H.new()
 for i in range(6):
  var start=h.start_position(i)
  for key in h.STATIONS:
   var t=h.station(key)
   var p=h.path(start,t)
   if h.STATIONS[key].zone==i or key=="ration": print("PATH ",i," ",key," start=",start," target=",t," points=",p.size())
 print("stations all:")
 for key in h.STATIONS: print(key," zone",h.STATIONS[key].zone," pos",h.station(key))
 quit()
