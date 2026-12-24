extends SceneTree

# Contact sheet of every clip for one wizard. Needs a display:
# godot --path . --script res://tests/rig_preview.gd  ->  ../artifacts/rig.png
# After --, add --hero=0..4 to pick the wizard, --back for larger chase camera views only (rig-back.png),
# or --all for every wizard side by side (rig-all.png).
const Dog = preload("res://actors/costume.gd")
const DT := 1.0/60
const RUN := Vector3(0,0,-11.5)
const COLUMNS := 6
# label, velocity, grounded, sliding, cast interval, down, camera yaw
const ROWS = [
	["idle",Vector3.ZERO,true,false,0,false,200],
	["walk front",RUN,true,false,0,false,205],
	["walk side",RUN,true,false,0,false,90],
	["strafe behind",Vector3(11.5,0,0),true,false,0,false,20],
	["idle behind",Vector3.ZERO,true,false,0,false,0],
	["run behind",RUN,true,false,0,false,-25],
	["slide behind",RUN,true,true,0,false,10],
	["slide side",RUN,true,true,0,false,90],
	["slide front",RUN,true,true,0,false,215],
	["cast side",Vector3.ZERO,true,false,40,false,120],
	["cast run behind",RUN,true,false,20,false,15],
	["air",Vector3(0,4,-8),false,false,0,false,215],
	["down",Vector3.ZERO,true,false,0,true,215],
]

# One frame of each per wizard, for --all.
const LINEUP = ["walk front","idle behind","run behind","slide behind","slide side","slide front","air","cast side"]

func _initialize(): call_deferred("_render")

func _render():
	var args := OS.get_cmdline_user_args()
	var back := "--back" in args
	var all := "--all" in args
	var hero := 0
	for arg in args:
		if arg.begins_with("--hero="): hero = int(arg.trim_prefix("--hero="))
	var cell := 460 if back else 300 if all else 230
	var columns := 1 if all else 3 if back else COLUMNS
	var rows := ROWS.filter(func(row): return row[0] in LINEUP if all else not back or "behind" in row[0])
	var heroes: Array = range(Dog.Progress.HEROES.size()) if all else [hero]
	var size := Vector2i(rows.size(),heroes.size()) if all else Vector2i(columns,rows.size())
	var sheet := Image.create_empty(cell*size.x,cell*size.y,false,Image.FORMAT_RGBA8)
	var view := SubViewport.new()
	view.size = Vector2i(cell,cell)
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("7fae72")
	view.add_child(world)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	floor_mesh.mesh.size = Vector2(6,6)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color("5d8a55")
	floor_mesh.material_override = paint
	view.add_child(floor_mesh)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.fov = 32
	var shape := CapsuleShape3D.new()
	shape.height = 1.95
	shape.radius = 0.44
	for who in heroes:
		for r in rows.size():
			var row = rows[r]
			cam.position = Vector3(0,2.5 if "behind" in row[0] else 1.7,4.6).rotated(Vector3.UP,deg_to_rad(row[6]))
			cam.look_at(Vector3(0,0.95,0))
			var dog = Dog.new()
			view.add_child(dog)
			dog.build(Color.WHITE,shape)
			dog.dress(who)
			var spacing := 24 if "idle" in row[0] else 4
			if row[4]: spacing = 4
			for f in 30+spacing*(columns-1)+1:
				if row[4] and f>=28 and (f-28)%int(row[4])==0: dog.cast()
				dog.animate(DT,0,row[5],row[1],row[2],row[3])
				if f>=30 and (f-30)%spacing==0:
					await process_frame
					await RenderingServer.frame_post_draw
					var at := Vector2i(r,who) if all else Vector2i(int((f-30)/spacing),r)
					var shot := view.get_texture().get_image()
					shot.convert(Image.FORMAT_RGBA8)
					sheet.blit_rect(shot,Rect2i(0,0,cell,cell),at*cell)
			dog.free()
	var path := ProjectSettings.globalize_path("res://").path_join("../artifacts/rig-all.png" if all else "../artifacts/rig-back.png" if back else "../artifacts/rig.png")
	sheet.save_png(path)
	print("Saved ",path)
	quit()
