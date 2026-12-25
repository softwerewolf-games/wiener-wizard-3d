extends Node3D

# Stage the crew in camera space, with the selected wizard in front.
const Costume = preload("res://actors/costume.gd")
const MARKS = [Vector3.ZERO, Vector3(-1.04,0,-0.95), Vector3(1,0,-0.8)]
var crew: Array[Costume] = []
var camera := Camera3D.new()
var hero := 0:
	set(value):
		hero = value
		var lineup := [hero]
		for i in 3:
			if i!=hero: lineup.append(i)
		for i in crew.size(): crew[i].dress(lineup[i])

func _ready():
	rotation.y = -PI/4
	add_child(camera)
	camera.position = Vector3(-0.99,0.82,4.1)
	camera.rotation.x = 0.04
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
	for i in crew.size():
		crew[i].animate(dt,PI-0.4+i*0.23,false)
