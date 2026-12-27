extends ArrayMesh

# A flat strip that slash.gdshader bends into the wake behind a swinging blade.
const STEPS := 32

func _init():
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for i in STEPS+1:
		for side in 2:
			points.append(Vector3.ZERO)
			uvs.append(Vector2(float(i)/STEPS,side))
		if i<STEPS: order.append_array([i*2,i*2+1,i*2+2,i*2+2,i*2+1,i*2+3])
	var data := []
	data.resize(ARRAY_MAX)
	data[ARRAY_VERTEX] = points
	data[ARRAY_TEX_UV] = uvs
	data[ARRAY_INDEX] = order
	add_surface_from_arrays(PRIMITIVE_TRIANGLES,data)
	# The shader decides where the strip goes. It never leaves a unit circle.
	custom_aabb = AABB(Vector3(-1,0,-1),Vector3(2,1,2))
