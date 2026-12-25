extends RefCounted

# Batch textured parts in local coordinates. Each batch becomes one draw per
# pass regardless of how many different paint colors and tiles it uses.
const Tiles = preload("res://arena/tiles.gd")
const TILE := 4.0 # metres to a tile
var frame := Transform3D.IDENTITY
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var layers := PackedVector2Array()
var indices := PackedInt32Array()
var material: Material
var skin := Tiles.PAINTED # tile for the parts that follow
var tinted := false # whether they take their batch's own color

func _init():
	var flat := StandardMaterial3D.new()
	flat.vertex_color_use_as_albedo = true
	flat.vertex_color_is_srgb = true
	flat.roughness = 0.87
	material = flat

func place(pos: Vector3 = Vector3.ZERO, yaw := 0.0):
	frame = Transform3D(Basis(Vector3.UP, yaw), pos)

func use(tile:int, takes_tint := false):
	skin = tile
	tinted = takes_tint

func _corner(p:Vector3, n:Vector3, color:Color, uv:Vector2):
	vertices.append(frame*p)
	normals.append(n)
	colors.append(color)
	uvs.append(uv)
	layers.append(Vector2(skin,1.0 if tinted else 0.0))

# Lay the tile flat on a face, upright, starting from the face's own position
# so neighbours do not repeat.
func _flat(points:Array, color:Color):
	var side:Vector3 = (points[1]-points[0]).normalized()
	var face:Vector3 = (points[1]-points[0]).cross(points[2]-points[0]).normalized()
	var rise := face.cross(side)
	var n := (frame.basis*face).normalized()
	var a:Vector3 = points[0]
	var from := Vector2(a.x+a.z,-a.y)
	for p:Vector3 in points: _corner(p,n,color,(from+Vector2((p-a).dot(side),-(p-a).dot(rise)))/TILE)

func tri(a: Vector3, b: Vector3, c: Vector3, color: Color):
	var ix := vertices.size()
	_flat([a,b,c],color)
	indices.append_array(PackedInt32Array([ix,ix+2,ix+1]))

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color):
	var ix := vertices.size()
	_flat([a,b,c,d],color)
	indices.append_array(PackedInt32Array([ix,ix+2,ix+1,ix,ix+3,ix+2]))

# Part of a tile stretched over a face. Corners run from the bottom left.
func picture(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tile:int, part := Rect2(0,0,1,1), color := Color.WHITE):
	var before := skin
	skin = tile
	var n := (frame.basis*(b-a).cross(c-a)).normalized()
	var ix := vertices.size()
	_corner(a,n,color,Vector2(part.position.x,part.end.y))
	_corner(b,n,color,part.end)
	_corner(c,n,color,Vector2(part.end.x,part.position.y))
	_corner(d,n,color,part.position)
	indices.append_array(PackedInt32Array([ix,ix+2,ix+1,ix,ix+3,ix+2]))
	skin = before

# A flat round picture, facing up unless turned.
func disc(p:Vector3, radius:float, tile:int, part := Rect2(0,0,1,1), count := 12, rot := Basis.IDENTITY):
	var before := skin
	skin = tile
	var n := (frame.basis*rot.y).normalized()
	var middle := part.get_center()
	var ix := vertices.size()
	_corner(p,n,Color.WHITE,middle)
	for i in count:
		var d := Vector2(sin(TAU*i/count),cos(TAU*i/count))
		_corner(p+rot*Vector3(d.x,0,d.y)*radius,n,Color.WHITE,middle+d*part.size/2)
		indices.append_array(PackedInt32Array([ix,ix+1+(i+1)%count,ix+1+i]))
	skin = before

# A closed ring of pipe about local z, for doughnuts, wheels and hoops.
func hoop(p:Vector3, radius:float, thick:float, color:Color, count := 10, sides := 5, rot := Basis.IDENTITY, turn := TAU):
	for i in count:
		var a := turn*i/count
		var b := turn*(i+1)/count
		pipe(p+rot*Vector3(sin(a),cos(a),0)*radius,p+rot*Vector3(sin(b),cos(b),0)*radius,thick,color,sides,-1.0,false,true)

func bulb(p:Vector3, size := 0.14, color := Color("ffd76a")):
	var before := skin
	skin = Tiles.GLOW
	oval(p,Vector3.ONE*size,color,4,2)
	skin = before

# One of the lettered boards in the SIGNS tile, centred at p and facing local +z.
func sign(p:Vector3, wide:float, row:int, rot := Basis.IDENTITY):
	var x := rot.x*wide/2
	var y := rot.y*wide/16
	picture(p-x-y,p+x-y,p+x+y,p-x+y,Tiles.SIGNS,Rect2(0,row/8.0,1,0.125))

func box(p: Vector3, size: Vector3, color: Color, rot := Basis.IDENTITY):
	var x := rot.x*size.x*0.5
	var y := rot.y*size.y*0.5
	var z := rot.z*size.z*0.5
	quad(p-x-y+z,p+x-y+z,p+x+y+z,p-x+y+z,color)
	quad(p+x-y-z,p-x-y-z,p-x+y-z,p+x+y-z,color)
	quad(p+x-y+z,p+x-y-z,p+x+y-z,p+x+y+z,color)
	quad(p-x-y-z,p-x-y+z,p-x+y+z,p-x+y-z,color)
	quad(p-x+y+z,p+x+y+z,p+x+y-z,p-x+y-z,color)
	quad(p-x-y-z,p+x-y-z,p+x-y+z,p-x-y+z,color)

# A box with every face showing the whole tile, for crates.
func cube(p:Vector3, size:Vector3, color:Color, tile:int, yaw := 0.0):
	var rot := Basis(Vector3.UP,yaw)
	for face in [Basis.IDENTITY,Basis(Vector3.UP,PI/2),Basis(Vector3.UP,PI),Basis(Vector3.UP,-PI/2),Basis(Vector3.RIGHT,-PI/2)]:
		var b:Basis = rot*face
		var half:Vector3 = (face.inverse()*size).abs()/2
		var x := b.x*half.x
		var y := b.y*half.y
		var z := b.z*half.z
		picture(p-x-y+z,p+x-y+z,p+x+y+z,p-x+y+z,tile,Rect2(0,0,1,1),color)

func pipe(a: Vector3, b: Vector3, radius: float, color: Color, count := 8, end := -1.0, cap := true, smooth := false):
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x)<0.9 else Vector3.UP).normalized()
	var v := axis.cross(u)
	var last := u
	var r := radius if end < 0 else end
	var tall := (b-a).length()
	var lean := axis*(radius-r)/maxf(tall,0.001)
	var from := Vector2(a.x+a.z,-a.y)
	var round_step := TAU*maxf(radius,r)/count
	for i in range(1,count+1):
		var t := TAU*i/count
		var d := u*cos(t)+v*sin(t)
		var ix := vertices.size()
		var n0 := (frame.basis*((last if smooth else last+d).normalized()+lean)).normalized()
		var n1 := (frame.basis*((d if smooth else last+d).normalized()+lean)).normalized()
		var uv := (from+Vector2(round_step*(i-1),0))/TILE
		var across := Vector2(round_step,0)/TILE
		var up := Vector2(0,-tall)/TILE
		_corner(a+last*radius,n0,color,uv)
		_corner(a+d*radius,n1,color,uv+across)
		if r == 0:
			_corner(b,(n0+n1).normalized(),color,uv+up+across*0.5)
			indices.append_array(PackedInt32Array([ix,ix+2,ix+1]))
		else:
			_corner(b+d*r,n1,color,uv+up+across)
			_corner(b+last*r,n0,color,uv+up)
			indices.append_array(PackedInt32Array([ix,ix+2,ix+1,ix,ix+3,ix+2]))
			if cap: tri(b,b+last*r,b+d*r,color)
		if cap: tri(a,a+d*radius,a+last*radius,color)
		last = d

# A run of thin pipe through several points, for ropes and rails.
func wire(points:Array, radius:float, color:Color, count := 3):
	for i in range(1,points.size()): pipe(points[i-1],points[i],radius,color,count,-1.0,false)

# A shape turned about the local y axis at p. Outline points are radius and
# height, from the bottom up.
func lathe(p:Vector3, outline:Array, color:Color, count := 10, smooth := true):
	for i in range(1,outline.size()):
		var a:Vector2 = outline[i-1]
		var b:Vector2 = outline[i]
		var slope := Vector2(b.y-a.y,a.x-b.x).normalized()
		var step := TAU*maxf(a.x,b.x)/count
		for j in count:
			var t0 := TAU*j/count
			var t1 := TAU*(j+1)/count
			var d0 := Vector3(sin(t0),0,cos(t0))
			var d1 := Vector3(sin(t1),0,cos(t1))
			var mid := (d0+d1).normalized()
			var n0 := frame.basis*((d0 if smooth else mid)*slope.x+Vector3.UP*slope.y)
			var n1 := frame.basis*((d1 if smooth else mid)*slope.x+Vector3.UP*slope.y)
			var ix := vertices.size()
			var uv := Vector2(step*j,-a.y)/TILE
			var over := Vector2(step,0)/TILE
			var up := Vector2(0,a.y-b.y-absf(a.x-b.x))/TILE
			_corner(p+d0*a.x+Vector3.UP*a.y,n0,color,uv)
			_corner(p+d1*a.x+Vector3.UP*a.y,n1,color,uv+over)
			_corner(p+d1*b.x+Vector3.UP*b.y,n1,color,uv+over+up)
			_corner(p+d0*b.x+Vector3.UP*b.y,n0,color,uv+up)
			if a.x>0: indices.append_array(PackedInt32Array([ix,ix+2,ix+1]))
			if b.x>0: indices.append_array(PackedInt32Array([ix,ix+3,ix+2]))

# lumps pushes the surface in and out, for leaves and rocks.
func oval(p: Vector3, size: Vector3, color: Color, count := 10, slices := 6, rot := Basis.IDENTITY, smooth := false, lumps := 0.0):
	var ring := PackedVector3Array()
	var outward := PackedVector3Array()
	for i in slices+1:
		var t := PI*i/slices
		for j in count:
			var a := TAU*j/count
			var d := Vector3(sin(a)*sin(t),-cos(t),cos(a)*sin(t))
			var push := 1.0
			if lumps>0: push += lumps*sin(d.x*5.1+p.x*3+p.y)*sin(d.y*4.3+p.z*2)*sin(d.z*4.7+p.y*2+1.0)*1.6
			ring.append(p+rot*(size*d*push))
			outward.append((frame.basis*(rot*(d/size))).normalized())
	for i in range(1,slices+1):
		for j in count:
			var q := i*count+j
			var k := (i-1)*count+j
			var l := (i-1)*count+(j+count-1)%count
			if not smooth:
				if i == 1: tri(ring[l],ring[q],ring[l+count],color)
				elif i == slices: tri(ring[l],ring[k],ring[q],color)
				else: quad(ring[l],ring[k],ring[q],ring[l+count],color)
				continue
			var ix := vertices.size()
			var wide := TAU*maxf(size.x,size.z)/count/TILE
			var tall := PI*size.y/slices/TILE
			var from := Vector2(p.x+p.z,p.y)/TILE
			_corner(ring[l],outward[l],color,from+Vector2(wide*(j-1),-tall*(i-1)))
			_corner(ring[k],outward[k],color,from+Vector2(wide*j,-tall*(i-1)))
			_corner(ring[q],outward[q],color,from+Vector2(wide*j,-tall*i))
			_corner(ring[l+count],outward[l+count],color,from+Vector2(wide*(j-1),-tall*i))
			if i<slices: indices.append_array(PackedInt32Array([ix,ix+3,ix+2]))
			if i>1: indices.append_array(PackedInt32Array([ix,ix+2,ix+1]))

func bake() -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_TEX_UV2] = layers
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,material)
	vertices.clear()
	normals.clear()
	colors.clear()
	uvs.clear()
	layers.clear()
	indices.clear()
	use(Tiles.PAINTED)
	place()
	return mesh

func flush(parent: Node3D, label: String, shadows := true) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = bake()
	if not shadows: item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item
