extends RefCounted

enum { KID, PUNK, LUNGE, GREEN, RED }
const SCENES = [
	preload("enemy_kid.glb"), preload("enemy_punk.glb"), preload("enemy_punk_lunge.glb"),
	preload("enemy_big_guy_green.glb"), preload("enemy_big_guy_red.glb")
]
# Both punk poses share one scale. Keep the feet on the local ground plane.
const HEIGHTS = [1.50, 1.88, 1.88, 2.27, 2.27]

# Combine the rigid parts for one draw call per pose.
static func merge(pose:int) -> ArrayMesh:
	var scene = SCENES[pose].instantiate()
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var shades := PackedVector2Array()
	var indices := PackedInt32Array()
	var material := ShaderMaterial.new()
	material.shader = preload("crowd.gdshader")
	material.render_priority = 1 # After the wizards, like the arena, for ink.
	for part in scene.find_children("*","MeshInstance3D"):
		var transform:Transform3D = part.transform
		var parent = part.get_parent()
		while parent != scene:
			transform = parent.transform * transform
			parent = parent.get_parent()
		var arrays = part.mesh.surface_get_arrays(0)
		if vertices.is_empty():
			material.set_shader_parameter("paint", part.mesh.surface_get_material(0).albedo_texture)
		uv.append_array(arrays[Mesh.ARRAY_TEX_UV])
		# The GLBs store grayscale shading. MultiMesh modulates COLOR per instance.
		for color in arrays[Mesh.ARRAY_COLOR]:
			shades.append(Vector2(color.r,0))
		var offset = vertices.size()
		for idx in arrays[Mesh.ARRAY_INDEX]: indices.append(offset + idx)
		for vertex in arrays[Mesh.ARRAY_VERTEX]:
			vertices.append((transform * vertex) * (1.9 / HEIGHTS[pose]))
	scene.free()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = shades
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,material)
	return mesh
