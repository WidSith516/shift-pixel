extends SceneTree
## 角色身份契约：性别、脸型、体型、服装和发型必须产生可检查差异。
const FACTORY = preload("res://resident_factory.gd")
const HAIR = preload("res://avatar_hair.gd")
const SHAPE = preload("res://body_shape.gd")

var passes := 0
var failures: Array = []
func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("AVIDENT PASS | ", label)
	else:
		failures.append(label)
		printerr("AVIDENT FAIL | ", label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var f=FACTORY.new()
	f.setup(20261108)
	var roster:Array=f.make_roster(24,20261108)
	var gender_counts:Dictionary={}
	var face_counts:Dictionary={}
	var hair_counts:Dictionary={}
	var clothing_counts:Dictionary={}
	var build_counts:Dictionary={}
	for p in roster:
		var av:Dictionary=p.avatar
		var g:=str(p.gender)
		gender_counts[g]=int(gender_counts.get(g,0))+1
		var face:Dictionary=SHAPE.face_shape_for(av)
		face_counts[str(face.get("id",""))]=true
		hair_counts[str(av.get("hair",{}).get("id",""))]=true
		clothing_counts[str(av.get("clothing",{}).get("id",""))]=true
		build_counts[str(av.get("build",1.0))]=true
		check(str(av.get("id",""))==str(p.get("id", "")),"avatar_id_matches:%s" % str(p.get("id", "")))
		check(str(av.get("sex",""))==g,"avatar_sex_matches:%s" % str(p.get("id", "")))
		check(not HAIR.build(str(av.get("hair",{}).get("id",""))).is_empty() or str(av.get("hair",{}).get("id","")) in ["hair_shaved","hair_hood","hair_headscarf","hair_kerchief"],"hair_buildable:%s" % str(p.get("id", "")))
	check(gender_counts.has("male") and gender_counts.has("female") and gender_counts.has("neutral"),"all_gender_buckets_present:%s" % str(gender_counts))
	check(face_counts.size()>=5,"face_shape_diversity:%d" % face_counts.size())
	check(hair_counts.size()>=12,"hair_style_diversity:%d" % hair_counts.size())
	check(clothing_counts.size()>=12,"clothing_diversity:%d" % clothing_counts.size())
	check(build_counts.size()>=4,"build_diversity:%d" % build_counts.size())
	var special_hairs:=0
	for hid in hair_counts:
		if str(hid) in ["hair_ponytail","hair_twin_braids","hair_long_braid","hair_half_up"]:special_hairs+=1
	check(special_hairs>=2,"long_or_tied_hair_present:%d" % special_hairs)
	print("AVIDENT HAIRS ", str(hair_counts))
	print("AVIDENT SUMMARY | passes=%d failures=%d genders=%s faces=%d hairs=%d clothes=%d builds=%d" % [passes,failures.size(),str(gender_counts),face_counts.size(),hair_counts.size(),clothing_counts.size(),build_counts.size()])
	quit(0 if failures.is_empty() else 1)
