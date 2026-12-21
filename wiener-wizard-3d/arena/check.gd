extends SceneTree
# Run with --script res://arena/check.gd, optionally with -- --photos.
const Park = preload("res://arena/park.gd")
var scene := Park.new()

func _initialize():
	call_deferred("_run")

func _run():
	var start := Time.get_ticks_msec()
	root.add_child(scene)
	print("Arena load time (ms) ",Time.get_ticks_msec()-start)
	if "--photos" in OS.get_cmdline_user_args():
		var cam := Camera3D.new()
		root.add_child(cam)
		var views := [
			[Vector3(10,6,17),Vector3(1,3,-7),48],
			[Vector3(-3,4,11),Vector3(-3,1.4,0),71],
			[Vector3(0,82,42),Vector3.ZERO,78],
			[Vector3(36,5,15),Vector3(60,3,22),64]
		]
		for i in views.size():
			cam.position = views[i][0]
			cam.look_at(views[i][1])
			cam.fov = views[i][2]
			for j in 4: await process_frame
			await RenderingServer.frame_post_draw
			var err := root.get_texture().get_image().save_png("/tmp/ww_park%d.png"%i)
			print("View ",i," save ",err," draw calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			if err != OK:
				quit(1)
				return
		quit()
		return
	var player := CharacterBody3D.new()
	player.collision_layer = 2
	player.collision_mask = 1
	player.floor_snap_length = 0.32
	player.add_to_group("wizard")
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.9
	capsule.radius = 0.35
	scene._collider(player,capsule,Vector3.UP*0.95)
	root.add_child(player)
	player.position = Vector3(0,0.25,6)
	var peak := 0.0
	for i in 335:
		await physics_frame
		var dir := scene._rad(Park.LONG_TRACK.x)
		if i==32:
			if not _check_routes() or scene.wheel.rotation.z<=0.01:
				printerr("Arena route or animation test failed")
				quit(1)
				return
			if not player.is_on_floor() or absf(player.position.y)>0.03:
				printerr("Spawn floor test failed")
				quit(1)
				return
			player.position = dir*18+Vector3.UP*0.1
		if i==160:
			if peak<3.5 or player.position.length()<36:
				printerr("Ramp crossing failed ",peak,player.position)
				quit(1)
				return
			print("Ramp peak ",peak)
			peak = 0.0
		if i>=32:
			player.velocity.x = dir.x*11
			player.velocity.z = dir.z*11
		player.velocity.y -= 26.0/60.0
		player.move_and_slide()
		peak = maxf(peak,player.position.y)
	print("Pad peak ",peak," boundary ",player.position.length())
	quit(0 if peak>9 and player.position.length()>=61 and player.position.length()<62.1 else 1)

func _check_routes() -> bool:
	var space := scene.get_world_3d().direct_space_state
	var error := 0.0
	for i in 180:
		var dir := scene._rad(TAU*i/180)
		for distance in [6,10,18,20,22,24,26,29,33,36,38,48,51,54]:
			var p: Vector3 = dir*distance
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*6,p-Vector3.UP,1))
			if hit.is_empty(): return false
			if (distance<=10 or distance>=48) and absf(hit.position.y)>0.01: return false
			error = maxf(error,absf(hit.position.y-scene.ground_height(p)))
	print("Maximum sampled terrain error ",error)
	return error<0.20
