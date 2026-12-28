extends SceneTree

const P = preload("res://progression.gd")
const Dog = preload("res://actors/costume.gd")
const TILE := Vector2i(360,408)

func _initialize():
	call_deferred("_render")

var rows := ceili(P.HEROES.size()/5.0)

func _render():
	var view = SubViewport.new()
	# Frame each wizard independently so tall hats never spill into another tile.
	view.size = TILE*2
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_4X
	root.add_child(view)
	var cam = Camera3D.new()
	view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.5
	cam.position = Vector3(0,1,6)
	var img := Image.create_empty(TILE.x*5,TILE.y*rows,false,Image.FORMAT_RGBA8)
	var dog = Dog.new()
	view.add_child(dog)
	dog.build(Color.WHITE,CapsuleShape3D.new())
	for i in P.HEROES.size():
		dog.dress(i)
		dog.animate(0.2,PI+0.19,false)
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := view.get_texture().get_image()
		var bounds := frame.get_used_rect()
		assert(bounds.has_area() and Rect2i(Vector2i.ONE,view.size-Vector2i(2,2)).encloses(bounds))
		var portrait := frame.get_region(bounds)
		var scale := 0.9*minf(float(TILE.x)/bounds.size.x,float(TILE.y)/bounds.size.y)
		portrait.resize(roundi(bounds.size.x*scale),roundi(bounds.size.y*scale),Image.INTERPOLATE_LANCZOS)
		var at := TILE*Vector2i(i%5,floori(i/5.0))+(TILE-portrait.get_size())/2
		img.blit_rect(portrait,Rect2i(Vector2i.ZERO,portrait.get_size()),at)
	img.save_png("res://ui/dogs.png")
	# Only the contact sheet needs smaller artwork.
	img.resize(1500,340*rows,Image.INTERPOLATE_LANCZOS)
	await _sheet(img)
	quit()

func _sheet(img: Image):
	var sheet = SubViewport.new()
	sheet.size = Vector2i(1500,110+400*rows)
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sheet)
	var board = Control.new()
	sheet.add_child(board)
	var atlas = ImageTexture.create_from_image(img)
	board.draw.connect(func():
		var font = ThemeDB.fallback_font
		var gold = Color("ffcf54")
		var paper = Color("fff4da")
		board.draw_rect(Rect2(0,0,1500,110+400*rows),Color("1d1631"))
		board.draw_string(font,Vector2(40,70),"WIENER WIZARD    /    THE ROSTER",0,-1,42,gold)
		board.draw_string(font,Vector2(1060,67),"%d WIZARDS   •   STARTING SPELLS"%P.HEROES.size(),2,400,21,paper)
		for i in P.HEROES.size():
			var row = P.HEROES[i]
			var src = Vector2(i%5*300,floori(i/5.0)*340)
			var at = Vector2(src.x,100+floori(i/5.0)*400)
			board.draw_rect(Rect2(at+Vector2(8,6),Vector2(284,386)),Color("382954") if i%2 else Color("453462"))
			board.draw_texture_rect_region(atlas,Rect2(at+Vector2(15,4),Vector2(270,306)),Rect2(src,Vector2(300,340)))
			board.draw_string(font,at+Vector2(0,329),row[0],1,300,28,paper)
			var title = P.B.SPELLS[row[1]].title
			board.draw_string(font,at+Vector2(0,365),title,1,300,21,gold)
	)
	await RenderingServer.frame_post_draw
	sheet.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://").path_join("../artifacts/roster.png"))
