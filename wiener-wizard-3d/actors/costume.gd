extends MeshInstance3D

var hurt := 0.0
var _accent: Color
var _material := StandardMaterial3D.new()

func build(accent: Color, shape: CapsuleShape3D) -> void:
	var capsule := CapsuleMesh.new()
	capsule.height = shape.height
	capsule.radius = shape.radius
	mesh = capsule
	position.y = shape.height * 0.5
	_accent = accent
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = accent
	material_override = _material

func animate(dt: float, facing: float, down: bool) -> void:
	rotation.y = facing
	rotation.z = PI * 0.5 if down else 0.0
	position.y = mesh.radius if down else mesh.height * 0.5
	if hurt > 0.0:
		hurt = move_toward(hurt, 0.0, dt * 4.8)
		_material.albedo_color = _accent.lerp(Color.WHITE, hurt)
