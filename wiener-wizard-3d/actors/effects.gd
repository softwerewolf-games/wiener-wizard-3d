extends Node3D

const COUNT := 40

var _pool: Array[MeshInstance3D] = []
var _speeds := PackedVector3Array()
var _life := PackedFloat32Array()
var _sizes := PackedVector3Array()
var _palette: Array[StandardMaterial3D] = []
var _ring: MeshInstance3D
var _pulse := 0.0
var _index := 0
var _trail := 0.0

func build(accent: Color) -> void:
	# Independent transform keeps spent sparks in world space.
	top_level = true
	global_transform = Transform3D.IDENTITY
	for color in [accent, Color("fffadc"), Color("ffb42d")]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_palette.append(mat)
	var mesh := SphereMesh.new()
	mesh.radial_segments = 5
	mesh.rings = 2
	_speeds.resize(COUNT)
	_sizes.resize(COUNT)
	_life.resize(COUNT)
	for i in COUNT:
		var spark := MeshInstance3D.new()
		spark.mesh = mesh
		spark.material_override = _palette[i%3]
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spark.visible = false
		add_child(spark)
		_pool.append(spark)
	_ring = MeshInstance3D.new()
	var hoop := TorusMesh.new()
	hoop.rings = 32
	hoop.ring_segments = 6
	hoop.inner_radius = 0.9
	hoop.outer_radius = 1.04
	_ring.mesh = hoop
	_ring.visible = false
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

func _spark(at: Vector3, motion: Vector3, size: Vector3, angle: float) -> void:
	var piece := _pool[_index]
	piece.visible = true
	piece.position = at
	piece.rotation = Vector3(0,angle,0)
	piece.scale = size
	_speeds[_index] = motion
	_life[_index] = 0.32
	_sizes[_index] = size
	_index = (_index+1)%COUNT

func burst(at: Vector3, midair: bool) -> void:
	_pulse = 0.27
	_ring.position = at + Vector3.UP*0.054
	_ring.material_override = _palette[0 if midair else 1]
	_ring.visible = true
	_ring.scale = Vector3.ONE*0.45
	for i in 14:
		var angle := i*TAU/14
		var outward := Vector3.BACK.rotated(Vector3.UP,angle)
		var lift := -2.0 if midair else 1.8 + i%3*0.7
		_spark(_ring.position+outward*0.35,outward*(3+i%4)+Vector3.UP*lift,Vector3(0.14,0.15,0.38),angle)

func step(dt: float, motion: Vector3, sliding: bool, alive: bool) -> void:
	if _pulse > 0:
		_pulse = maxf(0,_pulse-dt)
		var s := 1.9-5*_pulse
		_ring.scale = Vector3(s, maxf(0.01,_pulse*4), s)
		_ring.visible = _pulse > 0
	for i in COUNT:
		if _life[i] <= 0:
			continue
		_life[i] -= dt
		var spark := _pool[i]
		if _life[i] <= 0:
			spark.visible = false
			continue
		spark.position += _speeds[i]*dt
		_speeds[i] += Vector3.DOWN*dt*9
		spark.scale = _sizes[i]*(_life[i]/0.32)
	_trail -= dt
	if not alive or _trail > 0 or (motion.length() < 13.0 and not sliding):
		return
	_trail = 0.028
	var angle := atan2(motion.x,motion.z)
	var origin: Vector3 = get_parent().global_position
	for sign_x in [-1,1]:
		var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP,angle)*sign_x
		var pos := origin + side*0.35 + Vector3.UP*(0.13 if sliding else 0.63+_index%4*0.16)
		_spark(pos,side*1.3+Vector3.UP*1.3,Vector3(0.076,0.09,0.69),angle)
