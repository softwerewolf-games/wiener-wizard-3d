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
		corners.append(Vector3(c[0],piece.top(c[1]),c[1]))
		uv.append(Vector2(c[1],c[0]) if turn else Vector2(c[0],c[1]))
	_face(corners,uv,layer,piece.hue)

func _top(piece):
	var x:float = piece.half.x
	var z:float = piece.half.y
	if piece.kind==Grounds.FLAT:
		_patch(piece,-x+EDGE,x-EDGE,-z+EDGE,z-EDGE,Tiles.PAVE)
		_patch(piece,-x,x,-z,-z+EDGE,Tiles.STRIPE)
		_patch(piece,-x,x,z-EDGE,z,Tiles.STRIPE)
	else:
		_patch(piece,-x+EDGE,x-EDGE,-z,z,Tiles.PLANK)
	var inset := EDGE if piece.kind==Grounds.FLAT else 0.0
	_patch(piece,-x,-x+EDGE,-z+inset,z-inset,Tiles.STRIPE,true)
	_patch(piece,x-EDGE,x,-z+inset,z-inset,Tiles.STRIPE,true)

func _sides(piece):
	var x:float = piece.half.x
	var z:float = piece.half.y
	for wall in [[Vector2(-x,z),Vector2(x,z)],[Vector2(x,z),Vector2(x,-z)],[Vector2(x,-z),Vector2(-x,-z)],[Vector2(-x,-z),Vector2(-x,z)]]:
		var a:Vector2 = wall[0]
		var b:Vector2 = wall[1]
		var high_a:float = piece.top(a.y)
		var high_b:float = piece.top(b.y)
		if high_a+high_b<0.01: continue
		var length := a.distance_to(b)
		for part in [[0.0,0.0,maxf(0,high_a-BAND),maxf(0,high_b-BAND),Tiles.BOARD],[maxf(0,high_a-BAND),maxf(0,high_b-BAND),high_a,high_b,Tiles.STRIPE]]:
			_face([Vector3(a.x,part[0],a.y),Vector3(b.x,part[1],b.y),Vector3(b.x,part[3],b.y),Vector3(a.x,part[2],a.y)],
				[Vector2(0,part[0]),Vector2(length,part[1]),Vector2(length,part[3]),Vector2(0,part[2])],part[4],piece.hue)
