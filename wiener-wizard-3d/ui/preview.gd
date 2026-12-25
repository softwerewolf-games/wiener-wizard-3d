extends Node3D

# Stage the crew in camera space, with the selected wizard in front.
const Costume = preload("res://actors/costume.gd")
const MARKS = [Vector3.ZERO, Vector3(-1.04,0,-0.95), Vector3(1,0,-0.8)]
var crew: Array[Costume] = []
var camera := Camera3D.new()
var solo := false

func show_roster(index:int,unlocked:bool):
	solo = true
	crew[0].dress(index)
	crew[0].set_silhouette(not unlocked)
	crew[1].hide()
	crew[2].hide()
	camera.position = Vector3(-1.28,0.8,5.05)
	camera.rotation.x = -0.04

func show_crew(index:int):
	solo = false
	crew[0].set_silhouette(false)
	var lineup := [index]
	for i in crew.size():
		if i!=index: lineup.append(i)
	for i in crew.size():
		crew[i].show()
		crew[i].dress(lineup[i])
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
	for i in (1 if solo else crew.size()):
		crew[i].animate(dt,PI-0.4+i*0.23,false)
