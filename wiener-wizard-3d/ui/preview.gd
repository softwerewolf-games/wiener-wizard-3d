extends Node3D

# Stage the crew in camera space, with the selected wizard in front.
const Costume = preload("res://actors/costume.gd")
const MARKS = [Vector3.ZERO, Vector3(-1.04,0,-0.95), Vector3(1,0,-0.8)]
var crew: Array[Costume] = []
var camera := Camera3D.new()
var solo := false
# The party stands on four painted circles, one for each seat.
const SEATS = [Vector3(-3.15,0,-0.35), Vector3(-1.05,0,0.25), Vector3(1.05,0,0.25), Vector3(3.15,0,-0.35)]
const RING := 0.86
var party = null # The session's own dictionary while the lobby is open.
var seats := []

func show_party(members:Dictionary,colors:Array):
	solo = false
	for actor in crew: actor.hide()
	if seats.is_empty():
		for i in SEATS.size(): seats.append(_seat(i,colors[i]))
	party = members
	for seat in seats: seat.stage.show()
	camera.position = Vector3(-2.05,2.8,11.2)
	camera.rotation.x = -0.13
	_fill_seats()

func _hide_party():
	party = null
	for seat in seats: seat.stage.hide()

func _seat(index:int,color:Color) -> Dictionary:
	var stage := Node3D.new()
	stage.position = SEATS[index]
	add_child(stage)
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = RING
	floor_mesh.bottom_radius = RING
	floor_mesh.height = 0.02
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = RING
	ring_mesh.outer_radius = RING+0.11
	var paints := []
	for mesh in [floor_mesh,ring_mesh]:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.position.y = 0.03
		part.scale.y = 1.0 if mesh==floor_mesh else 0.35
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		part.material_override = paint
		stage.add_child(part)
		paints.append(paint)
	return {"stage":stage,"color":color,"floor":paints[0],"ring":paints[1],"actor":null,"hero":-1,"drop":0.0}

func _fill_seats():
	for i in seats.size():
		var seat:Dictionary = seats[i]
		var member = null
		for row in party.values():
			if row.slot==i: member = row
		var hero:int = member.hero if member else -1
		if hero!=seat.hero:
			seat.hero = hero
			if hero>=0:
				if not seat.actor:
					seat.actor = Costume.new()
					seat.stage.add_child(seat.actor)
					seat.actor.build(Color.WHITE,CapsuleShape3D.new())
				_dress(seat.actor,hero)
				seat.drop = 1.0
			if seat.actor: seat.actor.visible = hero>=0
		var lit:bool = member and (i==0 or member.ready)
		seat.ring.albedo_color = seat.color if member else Color("fff3cb")
		seat.floor.albedo_color = seat.color.darkened(0.25) if lit else Color("483352")

# Where a seat's name goes, in viewport pixels.
func seat_label(index:int) -> Vector2:
	return camera.unproject_position(to_global(SEATS[index]+Vector3(0,0,RING+0.2)))

# Only shrink tall costumes on the menu stage. Leave gameplay scale alone.
func _dress(actor:Costume,index:int):
	if actor._index==index: return
	actor.dress(index)
	actor.animate(0,0,false)
	var height := 2.0
	for part in actor._model.find_children("*","MeshInstance3D"):
		var local:Transform3D = actor.global_transform.affine_inverse()*part.global_transform
		height = maxf(height,(local*part.get_aabb()).end.y+actor.position.y)
	# Scale around the feet so the preview stays on its shadow.
	var factor := 2.0/height
	actor._model.scale *= factor
	actor._model.position.y = (actor._model.position.y+actor.position.y)*factor-actor.position.y

func show_roster(index:int,unlocked:bool):
	_hide_party()
	solo = true
	crew[0].show()
	_dress(crew[0],index)
	crew[0].set_silhouette(not unlocked)
	crew[1].hide()
	crew[2].hide()
	camera.position = Vector3(-1.28,0.8,5.05)
	camera.rotation.x = -0.04

func show_crew(index:int):
	solo = false
	_hide_party()
	crew[0].set_silhouette(false)
	var lineup := [index]
	for i in crew.size():
		if i!=index: lineup.append(i)
	for i in crew.size():
		crew[i].show()
		_dress(crew[i],lineup[i])
	camera.position = Vector3(-0.99,0.82,4.1)
	camera.rotation.x = 0.04

func _ready():
	rotation.y = -PI/4
	add_child(camera)
	camera.current = true
	get_viewport().size_changed.connect(_frame_crew)
	_frame_crew()
	for i in MARKS.size():
		var stand := Node3D.new()
		add_child(stand)
		stand.position = MARKS[i]
		var actor := Costume.new()
		stand.add_child(actor)
		actor.build(Color.WHITE,CapsuleShape3D.new())
		crew.append(actor)
		actor.animate(i*0.21,PI-0.4+i*0.23,false)

func _frame_crew():
	var viewport := get_viewport().get_visible_rect().size
	# Keep the same horizontal clearance for the menu in narrower windows.
	var ratio := viewport.aspect() / (16.0/9.0)
	camera.fov = rad_to_deg(2*atan(tan(deg_to_rad(18.5))/minf(1,ratio)))

func _process(dt):
	if party!=null:
		_fill_seats()
		for i in seats.size():
			var seat:Dictionary = seats[i]
			if seat.hero<0: continue
			var to:Vector3 = camera.position-SEATS[i]
			seat.actor.animate(dt,atan2(-to.x,-to.z),false)
			# A new wizard hops into the circle.
			seat.drop = move_toward(seat.drop,0.0,dt*2.6)
			seat.actor.position.y += sin(seat.drop*PI)*0.7
		return
	for i in (1 if solo else crew.size()):
		crew[i].animate(dt,PI-0.4+i*0.23,false)
