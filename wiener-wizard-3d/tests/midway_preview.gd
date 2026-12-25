extends SceneTree

# Render the production controls together without creating a game session.
class Gallery extends "res://ui/midway.gd":
	func _draw():
		scheme(true)
		draw_rect(Rect2(0,0,1280,720),background)
		sign_text("Midway",Vector2(52,68),60,248,CREAM,0)
		sign_text("/ Component library",Vector2(280,68),60,810,MUSTARD,0)
		for i in 6:
			var label = ["Actions","Hero & progress","Vitals","Spell tiles","Dialog","Input hints"][i]
			words("0%d  /  %s"%[i+1,label.to_upper()],54+(i%3)*404,156+floori(i/3.0)*248,21,MUSTARD)
		for i in 3:
			action_button(Rect2(54,186+i*60,330,50),"Locked" if i==2 else "Start Run",i==1,false,false,i==2,26,true)
		progress_plate(Vector2(458,186),4,146,0.64)
		plate(Rect2(458,286,342,68),PLUM,RED)
		sign_text("Wyatt Wiener",Vector2(474,320),25,166,CREAM,0)
		words("Pretzel Bite",782,320,20,CREAM,2,132)
		gauge(Rect2(862,186,350,74),"HP","72 / 100",0.72,HEALTH)
		gauge(Rect2(862,280,350,74),"Dash","12 m/s",0.94,MINT)
		var stone := art("spells/stone_shot")
		var bolt := art("spells/firebolt")
		spell_tile(Rect2(54,444,80,80),[stone],"1",false)
		spell_tile(Rect2(166,444,80,80),[bolt],"5",true)
		spell_tile(Rect2(278,444,80,80),[stone,bolt],"M",true)
		keycap(Rect2(48,438,30,22),"L")
		words("Basic",54,560,20)
		words("Max",166,560,20)
		words("Fusion",278,560,20)
		plate(Rect2(458,434,350,180))
		sign_text("Leave the run?",Vector2(633,484),32,306)
		action_button(Rect2(476,534,146,52),"Stay",true)
		action_button(Rect2(638,534,152,52),"Quit game",false)
		for i in 4:
			var x := 862+(i%2)*184
			var y := 450+floori(i/2.0)*68
			keycap(Rect2(x,y,68,36),["ENTER","ESC","A","B"][i])
			words("Select" if i%2==0 else "Back",x+82,y+18,21)
		draw_rect(Rect2(0,658,1280,62),PLUM)
		words("Choose your wizard",54,689,22,CREAM)
		words("↑ ↓  MOVE      ENTER  SELECT",1226,689,22,MUSTARD,2)

func _initialize():
	root.size = Vector2i(1280,720)
	root.content_scale_size = root.size
	root.add_child(Gallery.new())
	RenderingServer.frame_post_draw.connect(_save,CONNECT_ONE_SHOT)

func _save():
	var args := OS.get_cmdline_user_args()
	var path := args[0] if args else "user://midway.png"
	quit(root.get_texture().get_image().save_png(path))
