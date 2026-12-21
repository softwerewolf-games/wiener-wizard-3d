extends Node3D

const Grounds = preload("res://arena/grounds.gd")
const Paint = preload("res://arena/paint.gd")
const GOLD := Color("ffc338")
const INK := Color("382048")
const STRIPES := [Color("e93537"),Color("19c6bd"),Color("8950e0")]
const LABELS := ["Twin Twists  •  Manual casts split in two", "Soda Pop  •  Gain a third jump", "Flash Fry  •  Dashes leave burning grease"]
var boxes := []
var game
var collected := 0

func setup(session):
	game = session
	for i in 3:
		var art = Paint.new()
		var col:Color = STRIPES[i]
		art.box(Vector3.ZERO, Vector3(1.95,1.1,1.4),INK)
		art.box(Vector3.ZERO, Vector3(2,0.9,1.44),col)
		art.box(Vector3.UP*0.57,Vector3(2.15,0.33,1.59),GOLD)
		art.box(Vector3.UP*0.76,Vector3(2,0.1,1.44),col)
		for sign_x in [-1,1]:
			art.box(Vector3(sign_x*0.73,0.13,0),Vector3(0.19,1.43,1.62),GOLD)
			art.box(Vector3(0,0.26,sign_x*0.82),Vector3(0.4,0.49,0.12),INK)
			art.star(Vector3(0,0.28,sign_x*0.9),0.21,GOLD,Basis(Vector3.UP,PI if sign_x < 0 else 0.0))
		for side in [0,1]:
			art.star(Vector3.UP*2.05,1.05,INK,Basis(Vector3.UP,PI*side))
			art.star(Vector3.UP*2.05+Vector3.BACK*(0.05 if not side else -0.05),0.87,GOLD,Basis(Vector3.UP,PI*side))
		var box = MeshInstance3D.new()
		add_child(box)
		box.mesh = art.bake()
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
