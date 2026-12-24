extends Node3D

const R = preload("../rules.gd")
const Grounds = preload("res://arena/grounds.gd")
const SURFACE = preload("field.gdshader")

var active := {}
var anchors := {}
var unused:Array[MeshInstance3D] = []
var materials := {}
var plane := PlaneMesh.new()
var grid := PlaneMesh.new()

func setup(kit, capacity:int):
	grid.subdivide_width = 15
	grid.subdivide_depth = 15
	for type in [R.GREASE,R.GAS,R.WATER,R.INFERNO]:
		var mat = kit.material(SURFACE)
		mat.set_shader_parameter("element",float(R.FIRE if type==R.INFERNO else type))
		mat.set_shader_parameter("burning",type==R.INFERNO)
		mat.set_shader_parameter("gas",type==R.GAS)
		materials[type] = mat
	for i in capacity:
		var surface := MeshInstance3D.new()
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(surface)
		unused.append(surface)

# Ignition reuses the footprint. Drifting pools resample terrain as they move.
func _footprint(field, terrain:Callable) -> Mesh:
	if not terrain.is_valid(): return plane
	var arrays := grid.get_mesh_arrays()
	var vertices:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var flat := true
	for i in vertices.size():
		var height:float = terrain.call(field.pos+vertices[i]*field.radius)
		height = Grounds.drape(field.pos,field.pos+vertices[i]*field.radius,height)
		vertices[i].y = (height-field.pos.y)/field.radius
		if absf(vertices[i].y)>0.001: flat = false
	if flat: return plane
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _anchors(f, terrain:Callable) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in 10:
		var offset:Vector3 = Vector3.RIGHT.rotated(Vector3.UP,i*2.4+f.id)*(0.24+0.068*i)*f.radius
		var pos:Vector3 = f.pos+offset
		if terrain.is_valid(): pos.y = Grounds.drape(f.pos,pos,terrain.call(pos))
		if pos.distance_squared_to(f.pos)<=f.radius*f.radius: points.append(pos)
	return points

func sync(fields:Dictionary, terrain:Callable, clock:float, ignite:Callable):
	for mat in materials.values(): mat.set_shader_parameter("clock",clock)
	for id in active.keys():
		if not fields.has(id):
			var old:MeshInstance3D = active[id]
			old.mesh = null
			old.material_override = null
			unused.append(old)
			active.erase(id)
			anchors.erase(id)
	for f in fields.values():
		if not materials.has(f.type): continue
		var surface:MeshInstance3D = active.get(f.id)
		if not surface:
			if unused.is_empty(): continue
			surface = unused.pop_back()
			active[f.id] = surface
		var pos:Vector3 = f.pos+Vector3.UP*(0.058+0.002*(f.id%9))
		if not surface.mesh or surface.position.distance_squared_to(pos)>0.01:
			surface.position = pos
			surface.scale = Vector3.ONE*f.radius
			surface.mesh = _footprint(f,terrain)
			anchors[f.id] = _anchors(f,terrain)
		if surface.material_override==materials[R.GREASE] and f.type==R.INFERNO:
			ignite.call(f.pos,f.radius)
		surface.material_override = materials[f.type]
