extends MultiMeshInstance3D

# All ground in one draw call. Each puddle is an outline disc with a fill just
# above it, so the fills of linked puddles cover the outlines between them.
const R = preload("../rules.gd")
const Kit = preload("kit.gd")
const Grounds = preload("res://arena/grounds.gd")
const SURFACE = preload("field.gdshader")
# Ground type to palette row. Anything missing uses its own number.
const RAMP = {R.INFERNO:R.FIRE,R.SYRUP:Kit.STICKY,R.ACID:R.GAS,R.BLOOD:Kit.BLOOD,R.LAVA:Kit.CHEESE,R.CRUST:Kit.ASH}
enum { BURNING = 1, GAS = 2, LIVE = 4, OUTLINE = 8 }

class Patch:
	var type:int
	var slot := -1
	var live := false
	var pos:Vector3
	var radius := 0.0
	var slope:Basis
	var anchors:PackedVector3Array

var active := {}
var flares := []
var limit := 0

func setup(kit, capacity:int):
	limit = capacity
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = kit.material(SURFACE)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = PlaneMesh.new()
	multimesh.instance_count = capacity*2
	multimesh.visible_instance_count = 0

func _drape(centre:Vector3, at:Vector3, terrain:Callable) -> float:
	return Grounds.drape(centre,at,terrain.call(at))

# Follow ramps under the puddle, but stay level past a wall.
func _settle(patch:Patch, f, terrain:Callable):
	patch.pos = f.pos
	patch.slope = Basis.IDENTITY
	patch.anchors.clear()
	if terrain.is_valid():
		var x:Vector3 = Vector3.RIGHT*f.radius
		var z:Vector3 = Vector3.BACK*f.radius
		x.y = (_drape(f.pos,f.pos+x,terrain)-_drape(f.pos,f.pos-x,terrain))*0.5
		z.y = (_drape(f.pos,f.pos+z,terrain)-_drape(f.pos,f.pos-z,terrain))*0.5
		patch.slope = Basis(x/f.radius,Vector3.UP,z/f.radius)
	for i in (3 if f.radius>1.5 else 2):
		var offset:Vector3 = Vector3.RIGHT.rotated(Vector3.UP,i*2.4+f.id)*(0.2+0.27*i)*f.radius
		patch.anchors.append(f.pos+patch.slope*offset)

func sync(fields:Dictionary, terrain:Callable, clock:float, dt:float, ignite:Callable):
	material_override.set_shader_parameter("clock",clock)
	for id in active.keys():
		if not fields.has(id): active.erase(id)
	flares = flares.filter(func(row): return row[1]>clock)
	var count := 0
	for f in fields.values():
		if f.type>=R.GROUND_TYPES or f.type in [R.FIRE_WAVE,R.MARK] or active.size()>limit: continue
		var patch:Patch = active.get(f.id)
		var fresh := patch==null
		if fresh:
			patch = Patch.new()
			patch.type = f.type
			patch.radius = f.radius*0.35
			active[f.id] = patch
		var moved := fresh or patch.pos.distance_squared_to(f.pos)>0.01
		var live:bool = f.get("live",f.get("charge",0.0)>0 and f.get("fuse",0.0)<=0)
		# A settled puddle animates entirely in the shader. Repack both
		# instances if an earlier puddle expired and the slots shifted.
		if not moved and patch.slot==count and patch.radius==f.radius and patch.type==f.type and patch.live==live:
			count += 2
			continue
		patch.slot = count
		patch.live = live
		if moved: _settle(patch,f,terrain)
		# Spread into place instead of popping in at full size.
		patch.radius = move_toward(patch.radius,f.radius,dt*maxf(4.0,f.radius*6.0))
		if patch.type in [R.GREASE,R.SYRUP] and f.type==R.INFERNO and not flares.any(func(row): return row[0].distance_squared_to(f.pos)<12):
			flares.append([f.pos,clock+0.3])
			ignite.call(f.pos,f.radius*1.6)
		patch.type = f.type
		var flags := 0
		if f.type in [R.INFERNO,R.LAVA]: flags |= BURNING
		if f.type==R.GAS: flags |= GAS
		if live: flags |= LIVE
		var height:float = 0.05+0.003*(f.type%8)+(0.09 if f.type==R.GAS else 0.0)
		var basis := patch.slope*Basis.from_scale(Vector3(patch.radius,1,patch.radius))
		for fill in 2:
			var lift := height+0.012*fill
			# The coat from kills covers it.
			if f.type==R.BLOOD: lift = 0.024+0.008*fill
			multimesh.set_instance_transform(count,Transform3D(basis,patch.pos+Vector3.UP*lift))
			multimesh.set_instance_custom_data(count,Color(RAMP.get(f.type,f.type),flags if fill else flags|OUTLINE,patch.radius,0))
			count += 1
	multimesh.visible_instance_count = count
