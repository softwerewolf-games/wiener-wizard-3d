extends Node3D

const Progress = preload("res://progression.gd")
const Rig = preload("res://actors/rig.gd")
# Wizards from tools/build_roster.py are modelled to one scale, so a small or tall one stays that way.
# This puts their brow level with the first five.
const SCALE := 1.07
var hurt := 0.0
var _standing := 0.0
var _fallen := 0.0
var _index := -1
var _model: Node3D
var _paint: StandardMaterial3D
var _base_color: Color
var _accent: Color
var _rig: Rig

func build(accent: Color, shape: CapsuleShape3D) -> void:
	_standing = shape.height * 0.5
	_fallen = shape.radius
	position.y = _standing
	_accent = accent
	dress(0)

func dress(index: int) -> void:
	if index == _index: return
	fit(Progress.HEROES[index][0].to_lower().replace(" ", "_"))
	_index = index

func fit(slug: String) -> void:
	_index = -1
	_rig = null
	if _model: _model.free()
	_model = load("res://actors/dogs/%s_rigged.glb" % slug).instantiate()
	add_child(_model)
	var bounds := AABB()
	var shared := false
	_paint = null
	for part in _model.find_children("*","MeshInstance3D"):
		var relative = _model.global_transform.affine_inverse() * part.global_transform
		# A swappable hat marks a wizard built to scale. It never counts towards the size.
		if part.name == "Hat": shared = true
		else: bounds = bounds.merge(relative * part.get_aabb())
		var material = part.mesh.surface_get_material(0)
		if material.albedo_texture:
			if not _paint:
				_paint = material.duplicate()
				_base_color = _paint.albedo_color
				_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				_paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				_paint.emission_enabled = true
				_paint.emission = _accent.lightened(0.7)
				_paint.emission_energy_multiplier = hurt
			part.material_override = _paint
	_model.rotation.y = PI
	# The first five have the hat in the mesh and vary in size, so stretch those to the capsule.
	_model.scale = Vector3.ONE * (SCALE if shared else 2.0 * _standing / bounds.size.y)
	_model.position.y = -_standing - bounds.position.y * _model.scale.y
	_rig = Rig.new(_model)

func set_silhouette(enabled:bool) -> void:
	# Keep the texture alpha and rig animation while hiding its colors.
	_paint.albedo_color = Color.BLACK if enabled else _base_color

func animate(dt: float, facing: float, down: bool, velocity := Vector3.ZERO, grounded := true, sliding := false) -> void:
	_rig.step(dt,facing,velocity,grounded,sliding,down)
	# Every axis, or a lean added afterwards would build up.
	rotation = Vector3(0, facing, PI * 0.5 if down else 0.0)
	position.y = _fallen if down else _standing
	if hurt > 0.0:
		hurt = move_toward(hurt, 0.0, dt * 4.8)
		_paint.emission_energy_multiplier = hurt
