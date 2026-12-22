extends Node3D

const Progress = preload("res://progression.gd")
var hurt := 0.0
var _standing := 0.0
var _fallen := 0.0
var _index := -1
var _model: Node3D
var _paint: StandardMaterial3D
var _accent: Color

func build(accent: Color, shape: CapsuleShape3D) -> void:
	_standing = shape.height * 0.5
	_fallen = shape.radius
	position.y = _standing
	_accent = accent
	dress(0)

func dress(index: int) -> void:
	if index == _index: return
	if _model: _model.free()
	var slug = Progress.HEROES[index][0].to_lower().replace(" ", "_")
	_model = load("res://actors/dogs/%s.glb" % slug).instantiate()
	add_child(_model)
	# Preserve the supplied part transforms and inverted ink shells.
	var bounds := AABB()
	_paint = null
	for part in _model.find_children("*","MeshInstance3D"):
		var relative = _model.global_transform.affine_inverse() * part.global_transform
		bounds = bounds.merge(relative * part.get_aabb())
		var material = part.mesh.surface_get_material(0)
		if material.albedo_texture:
			if not _paint:
				_paint = material.duplicate()
				_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				_paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				_paint.emission_enabled = true
				_paint.emission = _accent.lightened(0.7)
				_paint.emission_energy_multiplier = hurt
			part.material_override = _paint
	_model.rotation.y = PI
	_model.scale = Vector3.ONE * (2.0 * _standing / bounds.size.y)
	_model.position.y = -bounds.get_center().y * _model.scale.y
	_index = index

func animate(dt: float, facing: float, down: bool) -> void:
	rotation.y = facing
	rotation.z = PI * 0.5 if down else 0.0
	position.y = _fallen if down else _standing
	if hurt > 0.0:
		hurt = move_toward(hurt, 0.0, dt * 4.8)
		_paint.emission_energy_multiplier = hurt
