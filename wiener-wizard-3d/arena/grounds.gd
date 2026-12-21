extends RefCounted

# The fence's inner face is the reference for movement, combat and scenery.
const RADIUS := 250.0
const RIM := RADIUS-0.5
const SPAWN_LIMIT := RADIUS-2.0
const MOB_LIMIT := RADIUS-1.0
const SHOT_LIMIT := RADIUS+4.0
const FIRST_LOOP := 56.0
const LOOP_STEP := 60.0
const SPOKE := 0.12
const GRID := 5.0
# Center the plaza inside a cell so the world axes are not collider seams.
const HALF := ceili(SHOT_LIMIT/GRID)+0.5
const ROW := int(HALF*2)+1
var heights := PackedFloat32Array()

static func prize(index:int) -> Vector3:
	var angle := SPOKE+(index*2+1)*PI/3
	return Vector3.BACK.rotated(Vector3.UP,angle)*(FIRST_LOOP+(index+0.5)*LOOP_STEP)

# Three ridges with alternating high points and low passes. Leave level
# lanes wide enough for the launch pads and a flat apron at the fence.
func _ridge(p:Vector3) -> float:
	var distance := p.length()-FIRST_LOOP
	if distance<=0 or distance>=3*LOOP_STEP: return 0.0
	var band := floori(distance/LOOP_STEP)
	var t := fmod(distance,LOOP_STEP)
	var angle := atan2(p.x,p.z)-SPOKE
	var crest := 8.0+band*1.4+3.4*cos(6*angle)+1.8*sin((8+band*2)*angle+band)
	return crest*smoothstep(7.2,30.0,minf(t,LOOP_STEP-t))

func build() -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	heights.resize(ROW*ROW)
	for z in ROW:
		for x in ROW:
			var p := Vector3(x-HALF,0,z-HALF)*GRID
			p.y = _ridge(p)
			heights[z*ROW+x] = p.y
			points.append(p)
			normals.append(Vector3.ZERO)
			if x==0 or z==0: continue
			var i := z*ROW+x
			indices.append_array(PackedInt32Array([i-ROW-1,i-ROW,i-1, i,i-1,i-ROW]))
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var n := (points[c]-points[a]).cross(points[b]-points[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size(): normals[i] = normals[i].normalized()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

# HeightMapShape3D uses unit spacing. Scale uniformly to preserve the
# physics backend's height map path and convert elevations to grid units.
func collider() -> CollisionShape3D:
	var shape := HeightMapShape3D.new()
	shape.map_width = ROW
	shape.map_depth = ROW
	var samples := heights.duplicate()
	for i in samples.size(): samples[i] /= GRID
	shape.map_data = samples
	var node := CollisionShape3D.new()
	node.shape = shape
	node.scale = Vector3.ONE*GRID
	return node

# Use the same triangle diagonal as the rendered and collision mesh.
func height(pos:Vector3) -> float:
	var x := pos.x/GRID+HALF
	var z := pos.z/GRID+HALF
	var i := floori(x)
	var j := floori(z)
	if i<0 or j<0 or i>=ROW-1 or j>=ROW-1: return 0.0
	x -= i
	z -= j
	var k := j*ROW+i
	var b := heights[k+1]
	var c := heights[k+ROW]
	if x+z<=1: return heights[k]*(1-x-z)+b*x+c*z
	return heights[k+ROW+1]*(x+z-1)+b*(1-z)+c*(1-x)
