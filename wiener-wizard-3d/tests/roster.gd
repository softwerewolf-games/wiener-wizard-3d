extends SceneTree

# Checks the wizards made by tools/build_roster.py: bones, clips, the shared slide,
# hat and bun bouncing apart, and that any hat fits any wizard. Pictures: roster_preview.gd.
const Rig = preload("res://actors/rig.gd")
const Costume = preload("res://actors/costume.gd")
const DT := 1.0/60
const RUN := Vector3(0,0,-11.5)
const ROSTER = ["corndog","foot_long","texas_tommy","danger_dog","pylsur","sled_dog","hipster","kc","coney","lil_smokie",
	"detroit","the_michigan","sonoran","dodger_dog","the_brat","kdog","ina_pickle","the_big_kielbowski",
	"the_wurst","ash_ketchup","barbie_q","anne_chovie","the_dogfather","old_dog","top_dog","paul_bunyan",
	"linksalot","bun_dmc","attila_the_bun","chili_con_carnage","frank_n_furter","raw_dog"]
# No bun and an empty hat slot. Water flies off instead.
const BARE = ["raw_dog"]

func _initialize(): call_deferred("_run")

func _run():
	var failed := _checks()+_sizes()
	print("ROSTER %s, %d wizards" % ["FAIL" if failed else "PASS",ROSTER.size()])
	quit(mini(failed,1))

func _dog(slug: String) -> Node3D:
	var dog: Node3D = load("res://actors/dogs/%s_rigged.glb" % slug).instantiate()
	root.add_child(dog)
	dog.set_meta("rig",Rig.new(dog))
	return dog

func _pose(dog: Node3D, sliding: bool, frames: int):
	for f in frames: dog.get_meta("rig").step(DT,0,RUN,true,sliding,false)

func _hat(dog: Node3D) -> MeshInstance3D: return dog.find_children("Hat","MeshInstance3D")[0]

func _checks() -> int:
	var failed := 0
	var wyatt := _dog("wyatt_wiener")
	_pose(wyatt,true,60)
	for slug in ROSTER:
		var bad := []
		var dog := _dog(slug)
		var bones: Skeleton3D = dog.find_children("*","Skeleton3D")[0]
		var hat := _hat(dog)
		if dog.find_children("*","MeshInstance3D").size()!=2: bad.append("needs a body mesh and a hat mesh")
		if not hat.get_parent() is BoneAttachment3D or hat.get_parent().bone_name!="hat": bad.append("hat is not on its bone")
		var bun_id := bones.find_bone("bun")
		var hat_id := bones.find_bone("hat")
		_pose(dog,false,40)
		var bun := []
		var lid := []
		for f in 60:
			_pose(dog,false,1)
			bun.append(bones.get_bone_pose_position(bun_id).y-bones.get_bone_rest(bun_id).origin.y)
			lid.append(bones.get_bone_pose_position(hat_id).y-bones.get_bone_rest(hat_id).origin.y)
		if bun.max()-bun.min()<0.05: bad.append("bun does not bounce")
		if lid.max()-lid.min()<0.03: bad.append("hat does not bounce")
		if lid.min()<-0.001: bad.append("hat sinks into the head")
		if absi(bun.find(bun.max())-lid.find(lid.max()))%15<2: bad.append("hat and bun peak together")
		_pose(dog,true,60)
		var model: Skeleton3D = wyatt.find_children("*","Skeleton3D")[0]
		for bone in ["root","chest","bun_top"]:
			if model.get_bone_pose_rotation(model.find_bone(bone)).angle_to(bones.get_bone_pose_rotation(bones.find_bone(bone)))>0.12:
				bad.append("slide differs from Wyatt at "+bone)
		# Hats share one origin and head size, so each must sit round its own brow line.
		var box := hat.mesh.get_aabb()
		if slug in BARE:
			if box.size.length()>0.01: bad.append("should have an empty hat slot")
			bad.append_array(_water(dog,bones))
		elif not box.has_point(Vector3(0,0.1,0)) or box.position.y<-0.8 or box.size.x<0.5: bad.append("hat is not modelled round the head")
		print("%s %s %s" % ["FAIL" if bad else "PASS",slug,", ".join(bad)])
		failed += int(not bad.is_empty())
		dog.free()
	wyatt.free()
	return failed

# Drops fly while he moves, stay above the ground, and are gone when he is down.
func _water(dog: Node3D, bones: Skeleton3D) -> Array:
	var bad := []
	var drops := range(bones.get_bone_count()).filter(func(i): return bones.get_bone_name(i).begins_with("drop"))
	for move in [["run",true,false],["slide",true,true],["jump",false,false]]:
		for f in 40: dog.get_meta("rig").step(DT,0,RUN,move[1],move[2],false)
		var most := 0
		var far := 0.0
		var low := 9.0
		for f in 90:
			dog.get_meta("rig").step(DT,0,RUN,move[1],move[2],false)
			var shown := 0
			for i in drops:
				var at := bones.get_bone_global_pose(i)
				if at.basis.get_scale().x<0.3: continue
				shown += 1
				far = maxf(far,Vector2(at.origin.x,at.origin.z).length())
				low = minf(low,at.origin.y)
			most = maxi(most,shown)
		if most<3 or far<0.5: bad.append("no water flies off in the "+move[0])
		if low<0: bad.append("water goes underground in the "+move[0])
	for f in 40: dog.get_meta("rig").step(DT,0,Vector3.ZERO,true,false,true)
	for i in drops:
		if bones.get_bone_pose_scale(i).x>0.01:
			bad.append("still dripping when down")
			break
	return bad

# In game, every wizard stands on the ground at the size it was modelled, whatever hat it wears.
func _sizes() -> int:
	var shape := CapsuleShape3D.new()
	shape.height = 1.95
	shape.radius = 0.44
	var dog = Costume.new()
	root.add_child(dog)
	dog.build(Color.WHITE,shape)
	var tall := {}
	var bad := []
	for i in Costume.Progress.HEROES.size():
		dog.dress(i)
		var slug = Costume.Progress.HEROES[i][4]
		if slug not in ROSTER:
			if absf(_span(dog).y-shape.height)>0.001: bad.append(slug+" changed size")
			continue
		var span := _span(dog)
		tall[slug] = span.y
		if absf(span.x)>0.001: bad.append(slug+" is off the ground")
		if not dog._model.scale.is_equal_approx(Vector3.ONE*Costume.SCALE): bad.append(slug+" was stretched")
	if tall.lil_smokie>tall.the_brat*0.7: bad.append("Lil Smokie is too big")
	if tall.foot_long<tall.the_brat*1.25: bad.append("Foot Long is too short")
	dog.dress(0)
	if absf(_span(dog).y-shape.height)>0.001: bad.append("dress after fit")
	print("%s sizes without hats: Lil Smokie %.2f m, The Brat %.2f m, Foot Long %.2f m %s" % [
		"FAIL" if bad else "PASS",tall.lil_smokie,tall.the_brat,tall.foot_long,", ".join(bad)])
	dog.free()
	return bad.size()

# Feet and height above the ground, leaving out a separate hat.
func _span(dog) -> Vector2:
	var box := AABB()
	for part in dog.find_children("*","MeshInstance3D",true,false):
		if part.name!="Hat": box = box.merge(dog._model.transform*(dog._model.global_transform.affine_inverse()*part.global_transform)*part.get_aabb())
	return Vector2(box.position.y+0.975,box.size.y)
