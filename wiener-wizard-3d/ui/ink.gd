extends Control

# Mobile MenuSkin, b9db8d3. Keep the palette and type roles together.
const DISPLAY = preload("res://ui/mobile/fonts/Derailed.otf")
const BODY = preload("res://ui/mobile/fonts/AtkinsonHyperlegible-Regular.ttf")
const BOLD = preload("res://ui/mobile/fonts/AtkinsonHyperlegible-Bold.ttf")
const FRANK = preload("res://ui/mobile/characters/frank.png")
const LOCK = preload("res://ui/mobile/art/ui/menu/lock.svg")
const WHITE = Color("faf7ef")
const NIGHT = Color("172333")
var background := Color("ece8de")
var paper := WHITE
var ink := NIGHT
var muted := Color("646b73")
var edge := Color("d8d4cb")
var accent := Color("bf3d43")
var teal := Color("2f7378")
var styles := {}
var textures := {}

func _init():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func scheme(dark:bool):
	background = Color("141b24") if dark else Color("ece8de")
	paper = Color("1e2833") if dark else WHITE
	ink = Color("e9eef4") if dark else NIGHT
	muted = Color("94a3b2") if dark else Color("646b73")
	edge = Color("31404f") if dark else Color("d8d4cb")
	accent = Color("cf4a50") if dark else Color("bf3d43")
	teal = Color("4fa9b0") if dark else Color("2f7378")

func box(r:Rect2,fill:Color,radius:=10,border:=0,outline:=Color.TRANSPARENT,raised:=false):
	var key = [fill,radius,border,outline,raised]
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(radius)
		style.set_border_width_all(border)
		style.border_color = outline
		if raised:
			style.shadow_color = Color(0.09,0.12,0.16,0.12)
			style.shadow_size = 5
			style.shadow_offset = Vector2(0,2)
		styles[key] = style
	draw_style_box(styles[key],r)

func words(s:String,x:float,y:float,pt:int,color:=ink,align:=0,limit:=0.0,heavy:=true,stroke:=0,font:Font=null):
	var f:Font = font if font else (BOLD if heavy else BODY)
	var width := f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	if limit>0 and width>limit:
		pt = maxi(10,floori(pt*limit/width))
		width = f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	var pos := Vector2(x-width*(align*0.5),y+(f.get_ascent(pt)-f.get_descent(pt))*0.5).round()
	if stroke: draw_string_outline(f,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,stroke,NIGHT)
	draw_string(f,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,color)

func centered(s:String,x:float,y:float,pt:int,color:=ink,limit:=0.0,stroke:=0):
	words(s,x,y,pt,color,1,limit,true,stroke)

func heading(s:String,x:float,y:float,pt:int,limit:float,color:=ink,align:=1):
	words(s.to_upper(),x,y,pt,color,align,limit,true,0,DISPLAY)

func art(id:String) -> Texture2D:
	if not textures.has(id): textures[id] = load("res://ui/mobile/icons/"+id+".png")
	return textures[id]

func picture(tex:Texture2D,x:float,y:float,extent:float,tint:=Color.WHITE):
	var dims := tex.get_size()
	dims *= extent/maxf(dims.x,dims.y)
	draw_texture_rect(tex,Rect2(Vector2(x,y)-dims/2,dims),false,tint)

func line(points:Array,color:Color,width:float):
	draw_polyline(PackedVector2Array(points),color,width,true)
