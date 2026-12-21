extends ArrayMesh

# One reusable mesh per batch. A unit-length channel runs along X. Every
# station stores its centre, tangent and ring coordinates for the shader.
const SIDES := 6
const STRIDE := SIDES+2
var centres := PackedVector3Array()
var directions := PackedVector3Array()
var profile := PackedVector2Array()
var radial := PackedVector2Array()
var halos := PackedInt32Array()
var tubes := PackedInt32Array()
var rng := RandomNumberGenerator.new()

# X maps from caster to victim. Rotate the two perpendicular axes around
# the strike direction and limit how far a long-range cast can wander.
static func basis_for(delta:Vector3,phase:float) -> Basis:
	var axis := delta.normalized()
	var reference := Vector3.UP if absf(axis.y)<0.97 else Vector3.RIGHT
	var lateral := axis.cross(reference).normalized().rotated(axis,phase)
	var spread := minf(delta.length(),6.5)
	return Basis(delta,lateral*spread,axis.cross(lateral)*spread)

func _init(contact:=false):
	rng.seed = 4189
	if contact: _contact()
	else: _bolt()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = centres
	arrays[Mesh.ARRAY_NORMAL] = directions
	arrays[Mesh.ARRAY_TEX_UV] = profile
	arrays[Mesh.ARRAY_TEX_UV2] = radial
	# Paint every halo before the white cores, including crossing strands.
	arrays[Mesh.ARRAY_INDEX] = halos+tubes
	add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)

func _bolt():
	var trunk := _path(Vector3.ZERO,Vector3.RIGHT,5,0.115)
	_channel(trunk,1.0,false)
	# One strand splits and rejoins. Two finer leaders die in the air.
	_channel(_path(trunk[7],trunk[21],4,0.12),0.39,false)
	_channel(_path(trunk[12],trunk[12]+Vector3(0.186,0.15,-0.12),3,0.047),0.55,true)
	_channel(_path(trunk[24],trunk[24]+Vector3(0.14,-0.14,0.10),3,0.042),0.48,true)

# Two torn arcs curling around the hit volume, open at both ends.
func _contact():
	for sign_x in [-1,1]:
		var path := PackedVector3Array()
		for j in 18:
			var u := float(j)/17.0
			var angle:float = sign_x*PI*0.5+2.56*u
			var pos := Vector3(sin(angle),sign_x*(u-0.5)*1.41,cos(angle))
			pos.y += rng.randf_range(-0.15,0.15)
			path.append(pos*rng.randf_range(0.84,1.16))
		_channel(path,0.80,true)

func _path(a:Vector3,b:Vector3,levels:int,roughness:float) -> PackedVector3Array:
	var points := PackedVector3Array([a,b])
	for level in levels:
		for i in range(points.size()-1,0,-1):
			var angle := rng.randf_range(0,TAU)
			var shift := Vector3(0,cos(angle),sin(angle))*rng.randf_range(0.35,1.0)
			var middle := points[i-1].lerp(points[i],rng.randf_range(0.34,0.66))
			points.insert(i,middle+shift*roughness)
		roughness *= 0.57
	return points

func _channel(path:PackedVector3Array,width:float,taper:bool):
	for i in path.size():
		var start := centres.size()
		var tangent := (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		var fraction := float(i)/(path.size()-1)
		var radius := width*(1.0-fraction if taper else 1.0)
		for j in STRIDE:
			centres.append(path[i])
			directions.append(tangent)
			# A pair of outer vertices forms a soft halo under each solid tube.
			profile.append(Vector2(radius,float(j<2)))
			if j<2: radial.append(Vector2(j*2-1,0))
			else: radial.append(Vector2.from_angle(TAU*(j-2)/SIDES))
			if i==0 or j==1: continue
			var a := start+j
			var b := start+2 if j==STRIDE-1 else a+1
			var indices := halos if j==0 else tubes
			indices.append_array(PackedInt32Array([a-STRIDE,a,b,b,b-STRIDE,a-STRIDE]))
