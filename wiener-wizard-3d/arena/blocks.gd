extends RefCounted

# Turns the park's pieces into one mesh of crisp, pixel-textured faces.
# UV is in tile units, UV2.x the tile layer and COLOR the stand's paint.
const Grounds = preload("res://arena/grounds.gd")
const Tiles = preload("res://arena/tiles.gd")
const BAND := 1.2
const EDGE := 1.0
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var layers := PackedVector2Array()
var indices := PackedInt32Array()
var frame := Transform3D.IDENTITY

func build(pieces:Array) -> ArrayMesh:
	for piece in pieces:
		frame = piece.frame
		_top(piece)
		_sides(piece)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_TEX_UV2] = layers
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

# Corners run anticlockwise seen from outside.
func _face(corners:Array, uv:Array, layer:int, hue:Color):
	var n:Vector3 = (corners[1]-corners[0]).cross(corners[2]-corners[0])
	if n.length()<0.001: n = (corners[2]-corners[0]).cross(corners[3]-corners[0])
	n = (frame.basis*n).normalized()
	var first := points.size()
	for i in 4:
		points.append(frame*corners[i])
		normals.append(n)
		colors.append(hue)
		uvs.append(uv[i]/8.0)
		layers.append(Vector2(layer,0))
	indices.append_array(PackedInt32Array([first,first+2,first+1,first,first+3,first+2]))

func _patch(piece, x0:float, x1:float, z0:float, z1:float, layer:int, turn:=false):
	var corners := []
	var uv := []
	for c in [[x0,z1],[x1,z1],[x1,z0],[x0,z0]]:
		corners.append(Vector3(c[0],piece.high,c[1]))
		uv.append(Vector2(c[1],c[0]) if turn else Vector2(c[0],c[1]))
	_face(corners,uv,layer,piece.hue)

func _top(piece):
	var x:float = piece.half.x
	var z:float = piece.half.y
	if piece.kind==Grounds.FLAT:
		_patch(piece,-x+EDGE,x-EDGE,-z+EDGE,z-EDGE,Tiles.PAVE)
		for side in [-1,1]:
			_patch(piece,-x,x,minf(side*z,side*(z-EDGE)),maxf(side*z,side*(z-EDGE)),Tiles.STRIPE)
			_patch(piece,minf(side*x,side*(x-EDGE)),maxf(side*x,side*(x-EDGE)),-z+EDGE,z-EDGE,Tiles.STRIPE,true)
		return
	# Planks to walk on, painted boards to surf on.
	var bands := [[-x,-x+EDGE,Tiles.STRIPE],[x-EDGE,x,Tiles.STRIPE]]
	if piece.kind==Grounds.CHUTE:
		var flat:float = Grounds.CHUTE_FLOOR
		bands += [[-x+EDGE,-flat,Tiles.BOARD],[-flat,flat,Tiles.PLANK],[flat,x-EDGE,Tiles.BOARD]]
	else: bands.append([-x+EDGE,x-EDGE,Tiles.BOARD if piece.kind==Grounds.RIDGE else Tiles.PLANK])
	for band in bands: _strip(piece,band[0],band[1],band[2])

# A smooth-shaded sheet between two lines along the piece.
func _strip(piece, x0:float, x1:float, layer:int):
	var ribs := []
	for x in piece.ribs():
		if x>x0-0.001 and x<x1+0.001: ribs.append(x)
	var stations:PackedFloat32Array = piece.stations()
	var first := points.size()
	for z in stations:
		for x in ribs:
			var along:float = z+piece.half.y+piece.start
			points.append(piece.surface(x,z))
			normals.append(piece.normal(x,z))
			colors.append(piece.hue)
			uvs.append((Vector2(x,along) if layer==Tiles.PLANK else Vector2(along,x))/8.0)
			layers.append(Vector2(layer,0))
	var wide := ribs.size()
	for k in stations.size()-1:
		for i in wide-1:
			var a:int = first+(k+1)*wide+i
			var d:int = first+k*wide+i
			indices.append_array(PackedInt32Array([a,d+1,a+1,a,d,d+1]))

func _sides(piece):
	var x:float = piece.half.x
	var z:float = piece.half.y
	var stations:PackedFloat32Array = piece.stations() if piece.kind!=Grounds.FLAT else PackedFloat32Array([-z,z])
	for k in stations.size()-1:
		_wall(piece,Vector2(-x,stations[k]),Vector2(-x,stations[k+1]))
		_wall(piece,Vector2(x,stations[k+1]),Vector2(x,stations[k]))
	if piece.kind==Grounds.CHUTE or piece.kind==Grounds.RIDGE: return
	_wall(piece,Vector2(-x,z),Vector2(x,z))
	_wall(piece,Vector2(x,-z),Vector2(-x,-z))

func _wall(piece, a:Vector2, b:Vector2):
	var high_a:float = maxf(0,piece.top(a.x,a.y))
	var high_b:float = maxf(0,piece.top(b.x,b.y))
	if high_a+high_b<0.01: return
	var u:float = a.y+piece.start+piece.half.y
	var v:float = b.y+piece.start+piece.half.y
	if a.y==b.y:
		u = 0
		v = a.distance_to(b)
	for part in [[0.0,0.0,maxf(0,high_a-BAND),maxf(0,high_b-BAND),Tiles.BOARD],[maxf(0,high_a-BAND),maxf(0,high_b-BAND),high_a,high_b,Tiles.STRIPE]]:
		_face([piece.spot(a.x,a.y,part[0]),piece.spot(b.x,b.y,part[1]),piece.spot(b.x,b.y,part[3]),piece.spot(a.x,a.y,part[2])],
			[Vector2(u,part[0]),Vector2(v,part[1]),Vector2(v,part[3]),Vector2(u,part[2])],part[4],piece.hue)
