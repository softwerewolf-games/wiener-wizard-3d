extends Node3D

const Grounds = preload("res://arena/grounds.gd")
const Paint = preload("res://arena/paint.gd")
const LABELS := ["Twin Twists  •  Split projectiles", "Soda Pop  •  Third jump", "Flash Fry  •  Burning dashes"]
const GRILL = Vector3(0,0,-4)
const GOLD = Color("ffc243")
const DARK = Color("321c41")
var boxes := []
var game
var collected := 0
var beacon:MeshInstance3D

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
	for i in 27:
		var box := MeshInstance3D.new()
		box.mesh = mesh
		add_child(box)
		var pos = Grounds.prize(i) if i<3 else Vector3.FORWARD.rotated(Vector3.UP,i*2.4)*(18+(i-3)*9)
		box.position = pos+Vector3.UP*(game.park.ground_height(pos)+0.78)
		boxes.append(box)
	art = Paint.new()
	art.pipe(Vector3.ZERO,Vector3.UP*0.25,2.1,DARK,24)
	art.pipe(Vector3.UP*0.25,Vector3.UP*1.4,0.95,Color("bf262e"),16,1.5)
	art.pipe(Vector3.UP*1.4,Vector3.UP*1.52,1.55,GOLD,24)
	for i in range(-4,5):
		var z = sqrt(2.1-i*i*0.09)
		art.pipe(Vector3(i*0.3,1.56,-z),Vector3(i*0.3,1.56,z),0.07,DARK)
	art.flush(self,"Summoning grill").position = GRILL
	art = Paint.new()
	art.pipe(Vector3.UP*2,Vector3.UP*3.6,0.0,GOLD,8,0.85)
	art.pipe(Vector3.UP*3.6,Vector3.UP*5,0.85,Color("ff6526"),8,0.01)
	beacon = art.flush(self,"Summon ready")
	beacon.position = GRILL
	beacon.visible = false

func can_summon(p) -> bool:
	return p.hp>0 and game.elapsed>=game.combat.summon_at and game.combat.boss_id<0 and p.position.distance_to(GRILL)<=4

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
		# The outer loot spiral has one chest every nine metres of radius.
		var spiral = clampi(roundi(Vector2(center.x,center.z).length()/9.0)+1,3,26)
		for j in 4:
			var i = j if j<3 else spiral
			if collected & (1<<i) or center.distance_squared_to(boxes[i].position)>5.76: continue
			update(collected | (1<<i))
			var item = p.build.loot_item(p)
			for ally in game.players.values():
				if ally!=p: ally.build.receive(ally,p.build.loot.back())
			game._announce((LABELS[i]+"  +  " if i<3 else "")+item)
			game.fx([["blast",boxes[i].position,i%3,4.0]])
			break

func _process(_delta):
	if not is_instance_valid(game.combat): return
	beacon.visible = game.elapsed>=game.combat.summon_at
	if beacon.visible: beacon.rotation.y = game.elapsed*2
