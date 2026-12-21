extends Node3D

const Grounds = preload("res://arena/grounds.gd")
const STRIPES := [Color("e93537"),Color("19c6bd"),Color("8950e0")]
const LABELS := ["Twin Twists  •  Manual casts split in two", "Soda Pop  •  Gain a third jump", "Flash Fry  •  Dashes leave burning grease"]
var boxes := []
var game
var collected := 0

func setup(session):
	game = session
	for i in 3:
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(2,1.56,1.5)
		box.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = STRIPES[i]
		box.material_override = material
		add_child(box)
		var pos = Grounds.prize(i)
		box.position = pos+Vector3.UP*(game.park.ground_height(pos)+0.78)
		boxes.append(box)

func update(mask:int):
	collected = mask
	for i in 3: boxes[i].visible = not (mask & (1<<i))
	for p in game.players.values(): p.triple_jump = bool(mask & 2)
	game.combat.twin = bool(mask & 1)

func step():
	if not game.host: return
	for i in 3:
		if collected & (1<<i): continue
		for p in game.players.values():
			if p.hp<=0 or (p.position+Vector3.UP).distance_to(boxes[i].position)>2.4: continue
			update(collected | (1<<i))
			game._announce(LABELS[i])
			game.fx([["blast",boxes[i].position,i,4.0]])
			break

func _process(_delta):
	for box in boxes:
		if box.visible: box.rotation.y = game.elapsed*1.6
