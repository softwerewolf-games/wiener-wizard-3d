extends RefCounted

# Batch flat-shaded parts in local coordinates. Each batch becomes one draw
# per pass regardless of how many different paint colors it uses.
var frame := Transform3D.IDENTITY
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var material := StandardMaterial3D.new()

func _init():
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.87

func place(pos: Vector3 = Vector3.ZERO, yaw := 0.0):
	frame = Transform3D(Basis(Vector3.UP, yaw), pos)

func tri(a: Vector3, b: Vector3, c: Vector3, color: Color):
	var n := frame.basis * (b-a).cross(c-a).normalized()
	var ix := vertices.size()
	for p: Vector3 in [a,b,c]:
		vertices.append(frame*p)
		normals.append(n)
		colors.append(color)
	indices.append_array(PackedInt32Array([ix,ix+2,ix+1]))

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color):
	var n := frame.basis * (b-a).cross(c-a).normalized()
	var ix := vertices.size()
	for p: Vector3 in [a,b,c,d]:
		vertices.append(frame*p)
		normals.append(n)
		colors.append(color)
	indices.append_array(PackedInt32Array([ix,ix+2,ix+1,ix,ix+3,ix+2]))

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

func pipe(a: Vector3, b: Vector3, radius: float, color: Color, count := 8, end := -1.0, cap := true):
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x)<0.9 else Vector3.UP).normalized()
	var v := axis.cross(u)
	var last := u
	for i in range(1,count+1):
		var t := TAU*i/count
		var d := u*cos(t)+v*sin(t)
		var r := radius if end < 0 else end
		if r == 0:
			tri(a+last*radius,a+d*radius,b,color)
		else:
			quad(a+last*radius,a+d*radius,b+d*r,b+last*r,color)
			if cap: tri(b,b+last*r,b+d*r,color)
		if cap: tri(a,a+d*radius,a+last*radius,color)
		last = d

func oval(p: Vector3, size: Vector3, color: Color, count := 10, slices := 6, rot := Basis.IDENTITY):
	var ring := PackedVector3Array()
	for i in slices+1:
		var t := PI*i/slices
		for j in count:
			var a := TAU*j/count
			var q := p+rot*(size*Vector3(sin(a)*sin(t),-cos(t),cos(a)*sin(t)))
			ring.append(q)
		if i == 0: continue
		for j in count:
			var q := ring[i*count+j]
			var k := (i-1)*count+j
			var l := (i-1)*count+(j+count-1)%count
			if i == 1:
				tri(ring[l],q,ring[l+count],color)
			elif i == slices:
				tri(ring[l],ring[k],q,color)
			else:
				quad(ring[l],ring[k],q,ring[l+count],color)

func star(p: Vector3, radius: float, color: Color, rot := Basis.IDENTITY, points := 5):
	var prev := p+rot.y*radius
	for i in range(1,2*points+1):
		var t := PI*i/points
		var next := p+(rot.y*cos(t)-rot.x*sin(t))*radius*(1.0 if i%2==0 else 0.49)
		tri(p,prev,next,color)
		prev = next

func bake() -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,material)
	vertices.clear()
	normals.clear()
	colors.clear()
	indices.clear()
	place()
	return mesh

func flush(parent: Node3D, label: String, shadows := true) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = bake()
	if not shadows: item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item
