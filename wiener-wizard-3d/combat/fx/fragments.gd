extends ArrayMesh

# One mesh instance per hit. Bake the lineup's trajectories once and
# animate them in the vertex shader without per-particle scene nodes.
func _init():
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var params := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in 34:
		var a := i*2.4
		var travel := 2.2+2.13*absf(cos(i*1.1))
		var arc := Vector3(cos(a)*travel,0.24+2.13*absf(sin(i*2.84)),sin(a)*travel)
		var size := 0.17+0.39*fposmod(i*0.381,1)
		var life := 0.42+0.59*fposmod(i*0.618,1)
		for star in (2 if i%4==0 else 1):
			var k := vertices.size()
			for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
				vertices.append(arc)
				uv.append(corner)
				params.append(Vector2(life,-size if star else size))
			indices.append_array(PackedInt32Array([k,k+1,k+2,k,k+2,k+3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = params
	arrays[Mesh.ARRAY_INDEX] = indices
	add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	custom_aabb = AABB(Vector3(-5,-2,-5),Vector3(10,6,10))
