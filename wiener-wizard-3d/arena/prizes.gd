extends Node3D

const Grounds = preload("res://arena/grounds.gd")
const Paint = preload("res://arena/paint.gd")
const LABELS := ["Twin Twists  •  Split projectiles", "Soda Pop  •  Third jump", "Flash Fry  •  Burning dashes"]
const GOLD = Color("ffc243")
const DARK = Color("321c41")
var boxes := []
var game
var collected := 0

func setup(session):
	game = session
	var art = Paint.new()
	art.box(Vector3.ZERO,Vector3(1.9,1.4,1.4),Color("b64819"))
	art.box(Vector3(0,0.2,0),Vector3(2,0.13,1.5),DARK)
	for side in [-1,1]:
		art.box(Vector3(side*0.69,0,0),Vector3(0.18,1.52,1.51),GOLD)
		art.box(Vector3(0,0.1,side*0.74),Vector3(0.42,0.47,0.12),GOLD)
		art.box(Vector3(0,0.1,side*0.81),Vector3(0.12,0.23,0.05),DARK)
	var mesh = art.bake()
	for i in LABELS.size():
		var box := MeshInstance3D.new()
		box.mesh = mesh
		add_child(box)
		var pos = Grounds.prize(i)
		box.position = pos+Vector3.UP*(game.park.ground_height(pos)+0.78)
		boxes.append(box)

func update(mask:int):
	collected = mask
	for i in boxes.size(): boxes[i].visible = not (mask & (1<<i))
	for p in game.players.values(): p.triple_jump = bool(mask & 2)
	game.combat.twin = bool(mask & 1)

func step():
	if not game.host: return
	for p in game.players.values():
		if p.hp<=0: continue
		var center:Vector3 = p.position+Vector3.UP
		for i in boxes.size():
			if collected & (1<<i) or center.distance_squared_to(boxes[i].position)>5.76: continue
			update(collected | (1<<i))
			game._announce(LABELS[i])
			game.fx([["blast",boxes[i].position,i%3,4.0]])
			break
